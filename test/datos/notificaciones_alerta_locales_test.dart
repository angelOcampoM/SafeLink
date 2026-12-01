// CAPA de pruebas: datos — notificaciones locales reales (G-02 · correcciones de LOGIC-02).
// El plugin se sustituye por un Android falso para comprobar qué notificaciones se retiran y
// con qué detalles se publica, sin método nativo ni Firebase.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/datos/notificaciones_alerta_locales.dart';
import 'package:safelink/datos/pantalla_bloqueo.dart';
import 'package:safelink/dominio/aviso_alerta.dart';
import 'package:safelink/dominio/configuracion.dart';
import 'package:safelink/main.dart' show notificacionesDeAvisos;

/// Android falso: guarda las cancelaciones y los últimos detalles mostrados.
class _AndroidAvisosFalso extends AndroidFlutterLocalNotificationsPlugin {
  _AndroidAvisosFalso();

  List<ActiveNotification> activas = const [];
  final canceladas = <int>[];
  int cancelAllLlamadas = 0;
  AndroidNotificationDetails? ultimosDetalles;

  @override
  Future<bool> initialize({
    required AndroidInitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback? onDidReceiveBackgroundNotificationResponse,
  }) async =>
      true;

  @override
  Future<void> createNotificationChannel(AndroidNotificationChannel notificationChannel) async {}

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    AndroidNotificationDetails? notificationDetails,
    String? payload,
  }) async {
    ultimosDetalles = notificationDetails;
  }

  @override
  Future<void> cancel({required int id, String? tag}) async => canceladas.add(id);

  @override
  Future<void> cancelAll() async => cancelAllLlamadas++;

  @override
  Future<List<ActiveNotification>> getActiveNotifications() async => activas;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _AndroidAvisosFalso android;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    android = _AndroidAvisosFalso();
    FlutterLocalNotificationsPlatform.instance = android;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  NotificacionesAlertaLocales crear() =>
      NotificacionesAlertaLocales(bloqueo: const PantallaBloqueoApagada());

  test('retirarTodas solo retira los avisos de G-02', () async {
    final notificaciones = crear();
    await notificaciones.mostrar(const AvisoAlerta(alertaId: 'alt-1', urgente: false));
    final idPropio = idNotificacionDe('alt-1');
    android.activas = [
      const ActiveNotification(id: 11, channelId: canalAvisosGuardia),
      ActiveNotification(id: idPropio),
      const ActiveNotification(id: 22, channelId: 'safelink_otro'),
      const ActiveNotification(id: 33),
    ];

    await notificaciones.retirarTodas();

    expect(android.canceladas, containsAll([11, idPropio]));
    expect(android.canceladas, isNot(contains(22)));
    expect(android.canceladas, isNot(contains(33)));
    expect(android.cancelAllLlamadas, 0);
  });

  test('la notificación de primer plano usa minutosAceptacion de la configuración', () async {
    final notificaciones = notificacionesDeAvisos(
      conAvisosNativos: true,
      bloqueo: const PantallaBloqueoApagada(),
      config: const Configuracion(minutosAceptacion: 2),
    );

    await notificaciones.mostrar(const AvisoAlerta(alertaId: 'alt-1', urgente: false));

    expect(android.ultimosDetalles?.timeoutAfter, 120000);
  });
}
