// CAPA: DATOS — notificación local de una alerta (G-02)
// G-02 Criterio 1: el aviso del push se convierte en una notificación de alarma.
// LOGIC-01 deja aquí solo los puntos de entrada del isolate de segundo plano; LOGIC-02 completa
// el contrato, el canal y las implementaciones.
// No hace: no lee el payload (eso es AvisoAlerta/CierreAviso) ni decide cuándo mostrar (eso es
// el coordinador).

import '../dominio/aviso_alerta.dart';

/// Punto de entrada desde el isolate de segundo plano de FCM (C-L01-4).
///
/// En este plan no hace nada: LOGIC-02 le pone el cuerpo.
Future<void> mostrarAvisoAlertaEnSegundoPlano(AvisoAlerta aviso) async {}

/// Retira la notificación de una alerta que ya no se puede aceptar (DEC-10).
///
/// En este plan no hace nada: LOGIC-02 le pone el cuerpo.
Future<void> retirarAvisoAlertaEnSegundoPlano(CierreAviso cierre) async {}

/// Despacha un `data` de FCM al punto de entrada que corresponda (C-L01-4).
///
/// Recibe el mapa y no el `RemoteMessage` para poder probarse sin Firebase (criterio 6e). Los
/// callbacks son solo para las pruebas; en producción se usan los dos puntos de entrada de arriba.
Future<void> despacharAvisoDePush(
  Map<String, Object?> datos, {
  Future<void> Function(AvisoAlerta aviso)? mostrar,
  Future<void> Function(CierreAviso cierre)? retirar,
}) async {
  final aviso = AvisoAlerta.desdeDatos(datos);
  if (aviso != null) {
    await (mostrar ?? mostrarAvisoAlertaEnSegundoPlano)(aviso);
    return;
  }
  // DEC-10: la alerta salió de `searching`; el teléfono retira su notificación.
  final cierre = CierreAviso.desdeDatos(datos);
  if (cierre != null) await (retirar ?? retirarAvisoAlertaEnSegundoPlano)(cierre);
}

/// Rutea un `data` recibido con la app visible (C-L01-1).
///
/// Se separa del `RemoteMessage` para poder probarse sin Firebase. Un `alert` va al stream de
/// avisos y un `alert_closed` al de cierres; lo inválido se descarta.
void despacharMensajeEnPrimerPlano(
  Map<String, Object?> datos, {
  required void Function(AvisoAlerta aviso) alAviso,
  required void Function(CierreAviso cierre) alCierre,
}) {
  final aviso = AvisoAlerta.desdeDatos(datos);
  if (aviso != null) {
    alAviso(aviso);
    return;
  }
  // DEC-10: la alerta salió de `searching`; el aviso se retira aunque la app esté visible.
  final cierre = CierreAviso.desdeDatos(datos);
  if (cierre != null) alCierre(cierre);
}

/// `timeoutAfter` de la notificación en milisegundos (LOGIC-02, C-L02-3; correcciones A y E).
///
/// Sale de `validoPor`, los segundos que le quedaban al aviso en el servidor, **acotados** entre
/// 60 s y `minutosAceptacion` × 60 s. Si no viene (backend sin LOGIC-05) se usa el tope.
/// No mira ningún reloj: `expiraEn` es solo informativo y un teléfono con la hora mal puesta no
/// acorta ni alarga el aviso.
int timeoutAfter(AvisoAlerta aviso, {required int minutosAceptacion}) {
  final topeMs = minutosAceptacion * 60000;
  final tope = topeMs < 60000 ? 60000 : topeMs;
  final valido = aviso.validoPor;
  if (valido == null) return tope;
  final ms = valido.inMilliseconds;
  if (ms < 60000) return 60000;
  if (ms > tope) return tope;
  return ms;
}
