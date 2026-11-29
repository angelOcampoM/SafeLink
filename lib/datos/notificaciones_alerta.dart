// CAPA: DATOS — notificación local de una alerta (G-02 · DEC-04 · DEC-08 · DEC-10 · DEC-11)
// G-02 Criterio 1: el aviso del push se convierte en una notificación de alarma. Aquí viven
// el contrato, los textos provisionales, el estado de permisos y las versiones apagada y
// simulada. El cuerpo de los dos puntos de entrada del isolate de segundo plano también.
// No hace: no lee el payload (eso es AvisoAlerta/CierreAviso) ni decide cuándo mostrar (eso
// es el coordinador). La redacción final de los textos es de UI-03.

import 'dart:async';

import '../dominio/aviso_alerta.dart';
import 'notificaciones_alerta_locales.dart';
import 'pantalla_bloqueo.dart';

/// Id del canal de G-02. Un canal no se puede endurecer después de crearlo: si algún día
/// cambian el sonido o la importancia, se crea `_v2` y se borra `_v1`.
const canalAvisosGuardia = 'safelink_alertas_guardia_v1';

/// Valor de `FLAG_INSISTENT`: el sonido se repite hasta que el guardia atiende.
const banderaInsistente = 4;

enum PermisoAviso { concedido, denegado, noAplica }

/// Estado de los permisos que afectan a los avisos (C-L02-2).
class EstadoAvisos {
  const EstadoAvisos({
    required this.notificaciones,
    required this.pantallaCompleta,
    required this.bateria,
  });

  final PermisoAviso notificaciones;
  final PermisoAviso pantallaCompleta;
  final PermisoAviso bateria;

  /// Sin push o fuera de Android: no hay nada que pedir ni que avisar.
  static const noAplica = EstadoAvisos(
    notificaciones: PermisoAviso.noAplica,
    pantallaCompleta: PermisoAviso.noAplica,
    bateria: PermisoAviso.noAplica,
  );

  /// Notificaciones o pantalla completa. La batería no impide que llegue la alerta.
  bool get faltaAlgo =>
      notificaciones == PermisoAviso.denegado || pantallaCompleta == PermisoAviso.denegado;

  bool get faltaNotificaciones => notificaciones == PermisoAviso.denegado;

  bool get faltaPantallaCompleta => pantallaCompleta == PermisoAviso.denegado;

  bool get faltaBateria => bateria == PermisoAviso.denegado;

  @override
  bool operator ==(Object other) =>
      other is EstadoAvisos &&
      other.notificaciones == notificaciones &&
      other.pantallaCompleta == pantallaCompleta &&
      other.bateria == bateria;

  @override
  int get hashCode => Object.hash(notificaciones, pantallaCompleta, bateria);

  @override
  String toString() =>
      'EstadoAvisos(${notificaciones.name}, ${pantallaCompleta.name}, ${bateria.name})';
}

/// Textos de la notificación y el canal (UI-03 · DEC-08). Regla dura (D23): sin nombre,
/// teléfono ni ubicación.
class TextosAvisoAlerta {
  const TextosAvisoAlerta({
    this.titulo = 'Nueva alerta cerca de ti',
    this.tituloUrgente = 'Alerta urgente cerca de ti',
    this.cuerpo = 'Toca para ver el detalle y aceptarla.',
    this.nombreCanal = 'Alertas de emergencia',
    this.descripcionCanal = 'Avisos de alertas cercanas. Suenan aunque el teléfono esté en silencio.',
  });

  final String titulo;
  final String tituloUrgente;
  final String cuerpo;
  final String nombreCanal;
  final String descripcionCanal;
}

/// Detalles ya calculados, sin depender del plugin. Así se prueban sin Android.
class DetallesNotificacion {
  const DetallesNotificacion({
    required this.id,
    required this.canalId,
    required this.titulo,
    required this.cuerpo,
    required this.payload,
    required this.pantallaCompleta,
    required this.insistente,
    required this.timeoutAfterMs,
    required this.audioDeAlarma,
    required this.categoriaAlarma,
  });

  final int id;
  final String canalId;
  final String titulo;
  final String cuerpo;

  /// Solo el `alertaId`, sin datos personales.
  final String payload;
  final bool pantallaCompleta;
  final bool insistente;
  final int timeoutAfterMs;
  final bool audioDeAlarma;
  final bool categoriaAlarma;
}

/// Construye los detalles desde el aviso (C-L02-3). No mira el reloj: `expiraEn` no interviene.
DetallesNotificacion detallesNotificacion(
  AvisoAlerta aviso,
  TextosAvisoAlerta textos,
  int minutosAceptacion, {
  bool pantallaCompleta = true,
}) =>
    DetallesNotificacion(
      id: aviso.idNotificacion,
      canalId: canalAvisosGuardia,
      titulo: aviso.urgente ? textos.tituloUrgente : textos.titulo,
      cuerpo: textos.cuerpo,
      payload: aviso.alertaId,
      pantallaCompleta: pantallaCompleta,
      insistente: aviso.urgente,
      timeoutAfterMs: timeoutAfter(aviso, minutosAceptacion: minutosAceptacion),
      audioDeAlarma: true,
      categoriaAlarma: true,
    );

abstract interface class NotificacionesAlerta {
  /// Crea el canal si no existe. Idempotente.
  Future<void> preparar();

  /// Muestra el aviso que ya pasó las reglas del coordinador. No lo descarta por su reloj.
  Future<void> mostrar(AvisoAlerta aviso, {bool pantallaCompleta = true});

  Future<void> retirar(String alertaId);
  Future<void> retirarTodas();

  /// Cancela las notificaciones del canal propio cuyo id ya no está en [vigentes].
  Future<void> retirarSalvo(Set<String> vigentes);

  /// El guardia tocó una notificación con la app viva, o la pantalla completa la abrió.
  Stream<String> get tocadas;

  /// La notificación que abrió la app en frío (con o sin toque).
  Future<String?> tocadaAlArrancar();

  Future<EstadoAvisos> estado();
  Future<EstadoAvisos> pedirPermisos();
  Future<void> abrirAjustesNotificaciones();
  Future<void> abrirAjustesPantallaCompleta();
  Future<void> abrirAjustesBateria();
}

/// Sin notificaciones: web, escritorio y pruebas sin push.
class NotificacionesAlertaApagadas implements NotificacionesAlerta {
  const NotificacionesAlertaApagadas();

  @override
  Future<void> preparar() async {}

  @override
  Future<void> mostrar(AvisoAlerta aviso, {bool pantallaCompleta = true}) async {}

  @override
  Future<void> retirar(String alertaId) async {}

  @override
  Future<void> retirarTodas() async {}

  @override
  Future<void> retirarSalvo(Set<String> vigentes) async {}

  @override
  Stream<String> get tocadas => const Stream.empty();

  @override
  Future<String?> tocadaAlArrancar() async => null;

  @override
  Future<EstadoAvisos> estado() async => EstadoAvisos.noAplica;

  @override
  Future<EstadoAvisos> pedirPermisos() async => EstadoAvisos.noAplica;

  @override
  Future<void> abrirAjustesNotificaciones() async {}

  @override
  Future<void> abrirAjustesPantallaCompleta() async {}

  @override
  Future<void> abrirAjustesBateria() async {}
}

/// Doble de pruebas: registra lo que le pidieron y permite simular toques y estados.
class NotificacionesAlertaSimuladas implements NotificacionesAlerta {
  NotificacionesAlertaSimuladas({
    this.estadoActual = EstadoAvisos.noAplica,
    this.estadoAlPedir,
    this.tocadaInicial,
    this.prepararPendiente,
    this.prepararFalla = false,
  });

  EstadoAvisos estadoActual;
  EstadoAvisos? estadoAlPedir;

  /// Lo que devuelve [tocadaAlArrancar].
  String? tocadaInicial;

  /// Si se indica, [preparar] espera a que se complete.
  final Future<void>? prepararPendiente;

  /// Si es `true`, [preparar] lanza.
  final bool prepararFalla;

  int preparadas = 0;
  int estadosLeidos = 0;
  int permisosPedidos = 0;
  int retiradasTodas = 0;
  int ajustesNotificaciones = 0;
  int ajustesPantallaCompleta = 0;
  int ajustesBateria = 0;

  final mostradas = <({AvisoAlerta aviso, bool pantallaCompleta})>[];
  final retiradas = <String>[];
  final retiradasSalvo = <Set<String>>[];

  final _tocadas = StreamController<String>.broadcast();

  void tocar(String alertaId) => _tocadas.add(alertaId);

  @override
  Future<void> preparar() async {
    preparadas++;
    if (prepararFalla) throw StateError('No se pudo preparar la notificación');
    final pendiente = prepararPendiente;
    if (pendiente != null) await pendiente;
  }

  @override
  Future<void> mostrar(AvisoAlerta aviso, {bool pantallaCompleta = true}) async =>
      mostradas.add((aviso: aviso, pantallaCompleta: pantallaCompleta));

  @override
  Future<void> retirar(String alertaId) async => retiradas.add(alertaId);

  @override
  Future<void> retirarTodas() async => retiradasTodas++;

  @override
  Future<void> retirarSalvo(Set<String> vigentes) async => retiradasSalvo.add({...vigentes});

  @override
  Stream<String> get tocadas => _tocadas.stream;

  @override
  Future<String?> tocadaAlArrancar() async => tocadaInicial;

  @override
  Future<EstadoAvisos> estado() async {
    estadosLeidos++;
    return estadoActual;
  }

  @override
  Future<EstadoAvisos> pedirPermisos() async {
    permisosPedidos++;
    final siguiente = estadoAlPedir;
    if (siguiente != null) estadoActual = siguiente;
    return estadoActual;
  }

  @override
  Future<void> abrirAjustesNotificaciones() async => ajustesNotificaciones++;

  @override
  Future<void> abrirAjustesPantallaCompleta() async => ajustesPantallaCompleta++;

  @override
  Future<void> abrirAjustesBateria() async => ajustesBateria++;

  Future<void> cerrar() => _tocadas.close();
}

/// Punto de entrada desde el isolate de segundo plano de FCM (C-L01-4).
///
/// Inicia el plugin dentro del isolate, crea el canal y muestra la alarma. No deja nada en
/// el log: ni coordenadas, ni el contenido del aviso.
Future<void> mostrarAvisoAlertaEnSegundoPlano(AvisoAlerta aviso) async {
  final notificaciones = NotificacionesAlertaLocales(bloqueo: const PantallaBloqueoApagada());
  await notificaciones.preparar();
  await notificaciones.mostrar(aviso);
}

/// Retira la notificación de una alerta que ya no se puede aceptar (DEC-10).
Future<void> retirarAvisoAlertaEnSegundoPlano(CierreAviso cierre) async {
  final notificaciones = NotificacionesAlertaLocales(bloqueo: const PantallaBloqueoApagada());
  await notificaciones.preparar();
  await notificaciones.retirar(cierre.alertaId);
}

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
