// CAPA de pruebas: datos — pantalla completa según la versión de Android (G-02 · D57).
// Antes de Android 14 no hay permiso que revisar: el estado debe ser noAplica, no concedido.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/datos/notificaciones_alerta_locales.dart';
import 'package:safelink/datos/pantalla_bloqueo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const canal = MethodChannel('safelink/avisos');
  final mensajero = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => mensajero.setMockMethodCallHandler(canal, null));

  test('antes de Android 14 la pantalla completa no aplica', () async {
    mensajero.setMockMethodCallHandler(canal, (llamada) async => null);

    expect(await PantallaBloqueoCanal().puedeUsarPantallaCompleta(), isNull);
    expect(estadoPantallaCompleta(null), PermisoAviso.noAplica);
    expect(estadoPantallaCompleta(true), PermisoAviso.concedido);
    expect(estadoPantallaCompleta(false), PermisoAviso.denegado);
  });
}
