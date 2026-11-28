// Despachador del aviso push de una alerta (D44) y de su cierre (DEC-10, LOGIC-05).
// Cuando una alerta entra a `searching` decide a quién avisar y se lo entrega al notificador
// (D43); cuando sale de `searching` avisa que ya no está disponible.
//
// Reglas:
//   - Se llama DESPUÉS del commit y fuera de la petición HTTP: `notifyPublished` y `notifyClosed`
//     no esperan al push (un notificador lento no retrasa el 201/200) y nunca lanzan.
//   - Se relee la alerta: para el aviso, si ya no está en `searching`, tiene guardia o no tiene
//     ubicación, no se envía. Para el cierre, solo si ya salió de `searching`.
//   - Destinatarios = los mismos que ven la alerta en el listado (isAlertAvailableToGuard), con un
//     token de sesión viva (D42). Un solo mensaje por alerta con todos los tokens, sin repetidos.
//     El cierre recalcula esa visibilidad sin la condición de estado e incluye a quien la ignoró
//     (C-L05-3).
//   - Tope de tokens por alerta (PUSH_MAX_TOKENS_PER_ALERT): si se rebasa, van los guardias más
//     cercanos (distancia desde su última ubicación o, si no hay, el centro de cobertura, como D37).
//   - Los tokens que el proveedor declara inválidos se borran, pero solo los de este envío.
//   - Los logs llevan solo ids y conteos: nunca tokens, coordenadas, teléfonos ni cuerpos.
import { haversineMeters, type GeoPoint } from '../domain/geo.js';
import { isAlertAvailableToGuard, toVisibilityGuard } from '../domain/guard-visibility.js';
import { isUrgent } from '../domain/priority.js';
import type { PrismaClient } from '../db/prisma.js';
import { AlertStatus, Role } from '../generated/prisma/enums.js';
import type { DevicesService } from '../modules/devices/service.js';
import { segundosRestantes, type PushLogger, type PushNotifier, type PushResult } from './push-notifier.js';

export interface AlertDispatcherDeps {
  prisma: PrismaClient;
  push: PushNotifier;
  devices: Pick<DevicesService, 'findLiveDevices' | 'deleteTokensOf'>;
  logger: PushLogger;
  /** Zona horaria IANA de los turnos (config TZ_SHIFTS). */
  timeZone: string;
  /** PUSH_MAX_TOKENS_PER_ALERT. */
  maxTokensPerAlert: number;
  /** ACCEPT_TIMEOUT_SECONDS: vida del aviso y momento en que el barrido escalaría la alerta. */
  acceptTimeoutSeconds: number;
  /**
   * Falso si no hay un notificador real (PUSH_PROVIDER=none y sin doble inyectado): se omite todo
   * el cálculo y las consultas, porque el no-op no enviaría nada.
   */
  enabled: boolean;
  /** Reloj inyectable para las pruebas. */
  now?: () => Date;
}

/** Lo mínimo de la alerta para decidir destinatarios. */
interface AlertaParaAviso {
  guardId: string | null;
  status: AlertStatus;
  lat: number | null;
  lng: number | null;
}

interface Destinatarios {
  tokens: string[];
  recipients: Set<string>;
  /** Tokens antes del tope, para el warn. */
  total: number;
}

export function createAlertDispatcher(deps: AlertDispatcherDeps) {
  const { prisma, push, devices, logger, timeZone, maxTokensPerAlert, acceptTimeoutSeconds, enabled } = deps;
  const now = deps.now ?? (() => new Date());

  /**
   * Calcula destinatarios y envía el aviso de una alerta. Punto de entrada reutilizable: BE-06
   * debe llamarlo cuando una alerta vuelva a `searching` (baja de un guardia con alerta en curso,
   * D44). Puede lanzar (error de base de datos o del notificador); `notifyPublished` lo absorbe.
   */
  async function dispatchAlert(alertId: string): Promise<void> {
    if (!enabled) return;
    const alert = await prisma.alert.findUnique({
      where: { id: alertId },
      select: { status: true, guardId: true, lat: true, lng: true, triggerMethod: true, statusChangedAt: true },
    });
    if (!alert || alert.status !== AlertStatus.searching || alert.guardId !== null) return;
    if (alert.lat === null || alert.lng === null) return;

    const at = now();
    // LOGIC-05: el aviso vence cuando el barrido escalaría la alerta. Un mensaje que ya venció
    // no se envía, porque FCM lo entregaría tarde.
    const expiresAt = new Date(alert.statusChangedAt.getTime() + acceptTimeoutSeconds * 1000);
    const restantes = segundosRestantes(expiresAt, at);
    if (restantes === null) return;

    const { tokens, recipients, total } = await calcularDestinatarios(alertId, alert, at);
    if (tokens.length === 0) return;
    if (total > maxTokensPerAlert) {
      logger.warn(
        { alertId, total, cap: maxTokensPerAlert },
        'Hay más tokens que el tope por alerta: se avisa a los guardias más cercanos',
      );
    }

    // Urgencia: la misma regla de prioridad del listado (disparo `shake`, domain/priority.ts).
    const result = await push.sendAlert({
      tokens,
      alertId,
      urgent: isUrgent(alert.triggerMethod),
      expiresAt: expiresAt.toISOString(),
      validForSeconds: restantes,
    });

    await borrarInvalidos(alertId, tokens, recipients, result);
    logger.info(
      { alertId, recipients: recipients.size, sent: result.sent, failed: result.failed },
      'Aviso push de alerta despachado',
    );
  }

  /**
   * Avisa que la alerta salió de `searching` (DEC-10, C-L05-3). Recalcula los destinatarios con
   * la visibilidad del despacho, sin la condición de estado, así que incluye al guardia que la
   * aceptó y a quien la ignoró. Un aviso viejo ya no se puede tocar: su notificación se retira.
   */
  async function dispatchClosed(alertId: string, at: Date = now()): Promise<void> {
    if (!enabled) return;
    const alert = await prisma.alert.findUnique({
      where: { id: alertId },
      select: { status: true, guardId: true, lat: true, lng: true, statusChangedAt: true },
    });
    // Solo si ya salió de `searching`: moverse estando en ella no cierra nada (criterio 5).
    if (!alert || alert.status === AlertStatus.searching) return;
    if (alert.lat === null || alert.lng === null) return;

    const { tokens, recipients } = await calcularDestinatarios(alertId, alert, at, {
      skipStatusCheck: true,
      incluirIgnoradas: true,
    });
    if (tokens.length === 0) return;

    // `statusChangedAt` ya es el momento del cierre (aceptación o escalamiento); por eso el
    // cálculo anterior siempre daba `acceptTimeoutSeconds`. Se deja explícito.
    const ttlSeconds = acceptTimeoutSeconds;
    const result = await push.sendAlertClosed({ tokens, alertId, ttlSeconds });

    await borrarInvalidos(alertId, tokens, recipients, result);
    logger.info(
      { alertId, recipients: recipients.size, sent: result.sent, failed: result.failed },
      'Aviso push de cierre despachado',
    );
  }

  /**
   * Guardias que verían la alerta ahora, con token de sesión viva: más cercanos primero y con el
   * tope. `skipStatusCheck` + `incluirIgnoradas` es lo que necesita el cierre (C-L05-3).
   */
  async function calcularDestinatarios(
    alertId: string,
    alert: AlertaParaAviso,
    at: Date,
    opciones: { skipStatusCheck?: boolean; incluirIgnoradas?: boolean } = {},
  ): Promise<Destinatarios> {
    const vacio: Destinatarios = { tokens: [], recipients: new Set(), total: 0 };
    if (alert.lat === null || alert.lng === null) return vacio;
    const location: GeoPoint = { lat: alert.lat, lng: alert.lng };

    const guards = await prisma.user.findMany({
      where: {
        role: Role.guard,
        isActive: true,
        guardProfile: {
          is: {
            coverageCenterLat: { not: null },
            coverageCenterLng: { not: null },
            coverageRadiusMeters: { not: null },
          },
        },
      },
      // Solo lo que usa la visibilidad y la distancia (minimización: sin hash, correo ni teléfono).
      select: {
        id: true,
        isActive: true,
        guardProfile: {
          select: {
            shiftStart: true,
            shiftEnd: true,
            coverageCenterLat: true,
            coverageCenterLng: true,
            coverageRadiusMeters: true,
            lastLocationLat: true,
            lastLocationLng: true,
          },
        },
      },
    });
    const ignoredBy = opciones.incluirIgnoradas
      ? new Set<string>()
      : new Set(
          (await prisma.alertIgnore.findMany({ where: { alertId }, select: { guardId: true } })).map((i) => i.guardId),
        );

    // guardId -> distancia a la alerta, solo de quienes la ven disponible.
    const distanceByGuard = new Map<string, number>();
    for (const user of guards) {
      const profile = user.guardProfile;
      if (!profile) continue;
      const guard = toVisibilityGuard(user, profile);
      const visible = isAlertAvailableToGuard(
        { guardId: alert.guardId, status: alert.status, location },
        guard,
        {
          now: at,
          timeZone,
          ignoredByGuard: ignoredBy.has(user.id),
          ...(opciones.skipStatusCheck === undefined ? {} : { skipStatusCheck: opciones.skipStatusCheck }),
        },
      );
      if (!visible || !guard.coverage) continue;
      // D37: sin última ubicación, la distancia parte del centro de cobertura.
      const origin: GeoPoint =
        profile.lastLocationLat !== null && profile.lastLocationLng !== null
          ? { lat: profile.lastLocationLat, lng: profile.lastLocationLng }
          : guard.coverage.center;
      distanceByGuard.set(user.id, haversineMeters(origin, location));
    }
    if (distanceByGuard.size === 0) return vacio;

    const devicesFound = await devices.findLiveDevices([...distanceByGuard.keys()], at);
    // Sin repetidos; más cercanos primero y, a igual distancia, orden estable por guardia y token.
    const byToken = new Map<string, { userId: string; distance: number }>();
    for (const d of devicesFound) {
      if (!byToken.has(d.token)) {
        byToken.set(d.token, { userId: d.userId, distance: distanceByGuard.get(d.userId) ?? Infinity });
      }
    }
    const cmp = (x: string, y: string): number => (x < y ? -1 : x > y ? 1 : 0);
    const ordered = [...byToken.entries()].sort(
      ([tokenA, a], [tokenB, b]) =>
        a.distance - b.distance || cmp(a.userId, b.userId) || cmp(tokenA, tokenB),
    );
    if (ordered.length === 0) return vacio;

    const chosen = ordered.slice(0, maxTokensPerAlert);
    return {
      tokens: chosen.map(([token]) => token),
      recipients: new Set(chosen.map(([, v]) => v.userId)),
      total: ordered.length,
    };
  }

  /** Borra solo los tokens de este envío y de sus destinatarios, nunca otros. */
  async function borrarInvalidos(
    alertId: string,
    tokens: string[],
    recipients: Set<string>,
    result: PushResult,
  ): Promise<void> {
    const sent = new Set(tokens);
    const invalid = [...new Set(result.invalidTokens)].filter((t) => sent.has(t));
    if (invalid.length === 0) return;
    const deleted = await devices.deleteTokensOf(invalid, [...recipients]);
    logger.warn({ alertId, invalid: deleted }, 'Tokens push inválidos borrados');
  }

  /**
   * Dispara el aviso sin esperar: la respuesta HTTP no depende del push. Un fallo solo deja
   * `{ alertId }` y el tipo de error (el mensaje podría llevar datos).
   */
  function notifyPublished(alertId: string): void {
    void dispatchAlert(alertId).catch((error: unknown) => {
      logger.warn(
        { alertId, errorType: error instanceof Error ? error.name : typeof error },
        'No se pudo despachar el aviso push de la alerta',
      );
    });
  }

  /** Igual que `notifyPublished`, para el cierre (DEC-10). Nunca lanza y no espera. */
  function notifyClosed(alertId: string): void {
    void dispatchClosed(alertId).catch((error: unknown) => {
      logger.warn(
        { alertId, errorType: error instanceof Error ? error.name : typeof error },
        'No se pudo despachar el aviso de cierre de la alerta',
      );
    });
  }

  return { dispatchAlert, notifyPublished, dispatchClosed, notifyClosed };
}

export type AlertDispatcher = ReturnType<typeof createAlertDispatcher>;
