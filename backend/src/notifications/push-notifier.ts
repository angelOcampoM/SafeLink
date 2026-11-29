// Notificaciones push de alertas (D43) y aviso de cierre (DEC-10, LOGIC-05).
// Interfaz PushNotifier con implementaciones intercambiables: no-op (por defecto), FCM HTTP v1 y
// un doble para pruebas.
//
// Reglas de seguridad (D23, D43):
//   - el payload no lleva nombre, teléfono ni ubicación: solo el tipo, el id de la alerta, la
//     urgencia y, en el aviso, cuánto le queda de vida (LOGIC-05, corrección E);
//   - el cierre lleva solo el tipo y el id (DEC-10);
//   - ninguna implementación escribe en logs tokens de dispositivo, access tokens ni la llave privada.

export interface PushAlertInput {
  /** Tokens de dispositivo de los guardias destinatarios (ya filtrados por sesión viva, D42). */
  tokens: string[];
  alertId: string;
  /** Prioridad alta de la alerta; viaja como dato para que la app elija el canal. */
  urgent: boolean;
  /** `statusChangedAt + ACCEPT_TIMEOUT` en ISO-8601 UTC. En el front es solo informativo. */
  expiresAt?: string;
  /**
   * Segundos que le quedan al aviso al enviarlo (LOGIC-05, corrección E). Es el mismo número que
   * el `ttl` de Android de ese mensaje.
   */
  validForSeconds?: number;
}

export interface PushClosedInput {
  tokens: string[];
  alertId: string;
  /** Vida del mensaje de cierre en segundos (mínimo 1). */
  ttlSeconds: number;
}

export interface PushResult {
  /** Mensajes que el proveedor aceptó. */
  sent: number;
  /** Tokens que no se pudieron entregar (incluye los inválidos). */
  failed: number;
  /** Tokens que el proveedor declaró inexistentes: quien llama debe borrarlos. */
  invalidTokens: string[];
}

export interface PushNotifier {
  /** Nunca lanza por un token: devuelve el resultado agregado. La entrega es de mejor esfuerzo. */
  sendAlert(input: PushAlertInput): Promise<PushResult>;
  /** DEC-10: avisa que la alerta salió de `searching`. Nunca lanza por un token. */
  sendAlertClosed(input: PushClosedInput): Promise<PushResult>;
}

/** Subconjunto del logger de Fastify/pino que usan los notificadores (siempre sin datos sensibles). */
export interface PushLogger {
  info(obj: Record<string, unknown>, msg: string): void;
  warn(obj: Record<string, unknown>, msg: string): void;
}

/** Datos del mensaje; FCM exige que todos los valores sean texto. */
export function buildPushData(
  alertId: string,
  urgent: boolean,
  expiresAt?: string,
  validForSeconds?: number,
): Record<string, string> {
  return {
    type: 'alert',
    alertId,
    urgent: urgent ? 'true' : 'false',
    ...(expiresAt === undefined ? {} : { expiresAt }),
    ...(validForSeconds === undefined ? {} : { validForSeconds: String(validForSeconds) }),
  };
}

/** Datos del cierre (DEC-10): solo el tipo y el id, nunca datos personales (D23). */
export function buildClosedPushData(alertId: string): Record<string, string> {
  return { type: 'alert_closed', alertId };
}

/**
 * Segundos que le quedan a un aviso hasta `expiresAt`, redondeados hacia arriba (LOGIC-05,
 * criterio 1b), o `null` si ya venció: un mensaje retrasado no debe llegar después.
 */
export function segundosRestantes(expiresAt: Date, now: Date): number | null {
  const ms = expiresAt.getTime() - now.getTime();
  if (!Number.isFinite(ms) || ms <= 0) return null;
  return Math.ceil(ms / 1000);
}
