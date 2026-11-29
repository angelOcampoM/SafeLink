// CAPA: DATOS — notificaciones locales reales con flutter_local_notifications (G-02 · DEC-04)
// G-02 Criterio 3: canal de tipo alarma, audio de alarma, pantalla completa y visibilidad
// pública. Los permisos se piden solo con permission_handler (corrección 5).
// No hace: no decide cuándo mostrar (eso es el coordinador) ni navega. No registra datos del
// aviso ni coordenadas; sus errores no se imprimen con contenido.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import '../dominio/aviso_alerta.dart';
import '../dominio/configuracion.dart';
import 'notificaciones_alerta.dart';
import 'pantalla_bloqueo.dart';

/// Implementación con el plugin. Solo se usa en Android.
class NotificacionesAlertaLocales implements NotificacionesAlerta {
  NotificacionesAlertaLocales({
    required PantallaBloqueo bloqueo,
    TextosAvisoAlerta textos = const TextosAvisoAlerta(),
    int? minutosAceptacion,
    FlutterLocalNotificationsPlugin? plugin,
  })  : _bloqueo = bloqueo,
        _textos = textos,
        _minutosAceptacion = minutosAceptacion ?? Configuracion.porDefecto.minutosAceptacion,
        _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final PantallaBloqueo _bloqueo;
  final TextosAvisoAlerta _textos;
  final int _minutosAceptacion;
  final FlutterLocalNotificationsPlugin _plugin;
  final _tocadas = StreamController<String>.broadcast();

  bool _inicializado = false;

  /// El archivo `res/raw/alerta_guardia.ogg` lo aporta el equipo (P-15). Mientras no esté se
  /// usa la alarma del sistema; el canal igual queda con uso de audio de alarma.
  static const _sonido = UriAndroidNotificationSound('content://settings/system/alarm_alert');

  late final AndroidNotificationChannel _canal = AndroidNotificationChannel(
    canalAvisosGuardia,
    _textos.nombreCanal,
    description: _textos.descripcionCanal,
    importance: Importance.max,
    playSound: true,
    sound: _sonido,
    enableVibration: true,
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<void> preparar() async {
    if (_inicializado) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (respuesta) {
        final payload = respuesta.payload;
        if (payload == null || payload.isEmpty) return;
        _tocadas.add(payload);
      },
    );
    await _android?.createNotificationChannel(_canal);
    _inicializado = true;
  }

  @override
  Future<void> mostrar(AvisoAlerta aviso, {bool pantallaCompleta = true}) async {
    await preparar();
    final detalles = detallesNotificacion(
      aviso,
      _textos,
      _minutosAceptacion,
      pantallaCompleta: pantallaCompleta,
    );
    await _plugin.show(
      id: detalles.id,
      title: detalles.titulo,
      body: detalles.cuerpo,
      notificationDetails: NotificationDetails(android: _androidDetails(detalles)),
      payload: detalles.payload,
    );
  }

  AndroidNotificationDetails _androidDetails(DetallesNotificacion detalles) =>
      AndroidNotificationDetails(
        detalles.canalId,
        _textos.nombreCanal,
        channelDescription: _textos.descripcionCanal,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        sound: _sonido,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: detalles.pantallaCompleta,
        autoCancel: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        timeoutAfter: detalles.timeoutAfterMs,
        additionalFlags: detalles.insistente ? Int32List.fromList(const [banderaInsistente]) : null,
      );

  @override
  Future<void> retirar(String alertaId) async {
    await preparar();
    await _plugin.cancel(id: idNotificacionDe(alertaId));
  }

  @override
  Future<void> retirarTodas() async {
    await _plugin.cancelAll();
  }

  @override
  Future<void> retirarSalvo(Set<String> vigentes) async {
    await preparar();
    final android = _android;
    if (android == null) return;
    final idsVigentes = {for (final id in vigentes) idNotificacionDe(id)};
    final activas = await android.getActiveNotifications();
    for (final notificacion in activas) {
      final id = notificacion.id;
      if (id == null || notificacion.channelId != canalAvisosGuardia) continue;
      if (idsVigentes.contains(id)) continue;
      await _plugin.cancel(id: id);
    }
  }

  @override
  Stream<String> get tocadas => _tocadas.stream;

  @override
  Future<String?> tocadaAlArrancar() async {
    await preparar();
    final detalles = await _plugin.getNotificationAppLaunchDetails();
    if (detalles == null || !detalles.didNotificationLaunchApp) return null;
    final payload = detalles.notificationResponse?.payload;
    return payload == null || payload.isEmpty ? null : payload;
  }

  @override
  Future<EstadoAvisos> estado() async {
    final permiso = await Permission.notification.status;
    final pantalla = await _bloqueo.puedeUsarPantallaCompleta();
    final exenta = await _bloqueo.exentaDeAhorroBateria();
    return EstadoAvisos(
      notificaciones: _dePermiso(permiso),
      pantallaCompleta: pantalla ? PermisoAviso.concedido : PermisoAviso.denegado,
      bateria: exenta ? PermisoAviso.concedido : PermisoAviso.denegado,
    );
  }

  @override
  Future<EstadoAvisos> pedirPermisos() async {
    await Permission.notification.request();
    return estado();
  }

  @override
  Future<void> abrirAjustesNotificaciones() async {
    await openAppSettings();
  }

  @override
  Future<void> abrirAjustesPantallaCompleta() => _bloqueo.abrirAjustesPantallaCompleta();

  @override
  Future<void> abrirAjustesBateria() => _bloqueo.abrirAjustesBateria();

  static PermisoAviso _dePermiso(PermissionStatus estado) =>
      estado.isGranted || estado.isLimited || estado.isProvisional
          ? PermisoAviso.concedido
          : PermisoAviso.denegado;
}
