// C-L01-4 · criterio 6e: despacho por tipo del manejador de segundo plano, sin Firebase.
// Un `alert` va a mostrar, un `alert_closed` va a retirar y lo inválido no toca nada.
// C-L01-1: con la app visible, un `alert_closed` va al stream de cierres.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/avisos_push.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/dominio/aviso_alerta.dart';

const _uuid = '3f2b8c1e-9a4d-4b6e-8f01-2c3d4e5f6a7b';

void main() {
  test('un alert llama a mostrar con el aviso y no a retirar', () async {
    final mostrados = <AvisoAlerta>[];
    final retirados = <CierreAviso>[];

    await despacharAvisoDePush(
      {'type': 'alert', 'alertId': _uuid, 'urgent': 'true'},
      mostrar: (aviso) async => mostrados.add(aviso),
      retirar: (cierre) async => retirados.add(cierre),
    );

    expect(mostrados, hasLength(1));
    expect(mostrados.single.alertaId, _uuid);
    expect(mostrados.single.urgente, isTrue);
    expect(retirados, isEmpty);
  });

  test('un alert_closed llama a retirar con el cierre y no a mostrar', () async {
    final mostrados = <AvisoAlerta>[];
    final retirados = <CierreAviso>[];

    await despacharAvisoDePush(
      {'type': 'alert_closed', 'alertId': _uuid},
      mostrar: (aviso) async => mostrados.add(aviso),
      retirar: (cierre) async => retirados.add(cierre),
    );

    expect(mostrados, isEmpty);
    expect(retirados, hasLength(1));
    expect(retirados.single.alertaId, _uuid);
    expect(retirados.single.idNotificacion, idNotificacionDe(_uuid));
  });

  test('un mensaje inválido no llama a ninguno de los dos', () async {
    final mostrados = <AvisoAlerta>[];
    final retirados = <CierreAviso>[];

    for (final datos in <Map<String, Object?>>[
      {},
      {'type': 'otro', 'alertId': _uuid},
      {'type': 'alert', 'alertId': 'alt-1', 'urgent': 'true'},
      {'type': 'alert', 'alertId': _uuid, 'urgent': 'quizá'},
      {'type': 'alert_closed'},
      {'type': 'alert_closed', 'alertId': 'no-es-uuid'},
    ]) {
      await despacharAvisoDePush(
        datos,
        mostrar: (aviso) async => mostrados.add(aviso),
        retirar: (cierre) async => retirados.add(cierre),
      );
    }

    expect(mostrados, isEmpty);
    expect(retirados, isEmpty);
  });

  group('despacho en primer plano (C-L01-1)', () {
    test('un alert va al stream de avisos y no al de cierres', () {
      final avisos = <AvisoAlerta>[];
      final cierres = <CierreAviso>[];

      despacharMensajeEnPrimerPlano(
        {'type': 'alert', 'alertId': _uuid, 'urgent': 'false'},
        alAviso: avisos.add,
        alCierre: cierres.add,
      );

      expect(avisos, hasLength(1));
      expect(avisos.single.alertaId, _uuid);
      expect(avisos.single.urgente, isFalse);
      expect(cierres, isEmpty);
    });

    test('un alert_closed va al stream de cierres y no se descarta', () {
      final avisos = <AvisoAlerta>[];
      final cierres = <CierreAviso>[];

      despacharMensajeEnPrimerPlano(
        {'type': 'alert_closed', 'alertId': _uuid},
        alAviso: avisos.add,
        alCierre: cierres.add,
      );

      expect(avisos, isEmpty);
      expect(cierres, hasLength(1));
      expect(cierres.single.alertaId, _uuid);
      expect(cierres.single.idNotificacion, idNotificacionDe(_uuid));
    });

    test('lo inválido no va a ninguno de los dos', () {
      final avisos = <AvisoAlerta>[];
      final cierres = <CierreAviso>[];

      for (final datos in <Map<String, Object?>>[
        {},
        {'type': 'otro', 'alertId': _uuid},
        {'type': 'alert', 'alertId': 'alt-1', 'urgent': 'true'},
        {'type': 'alert_closed', 'alertId': 'no-es-uuid'},
      ]) {
        despacharMensajeEnPrimerPlano(
          datos,
          alAviso: avisos.add,
          alCierre: cierres.add,
        );
      }

      expect(avisos, isEmpty);
      expect(cierres, isEmpty);
    });
  });

  test('AvisosPushSimulados expone los cierres de primer plano', () async {
    final push = AvisosPushSimulados();
    final cierres = <CierreAviso>[];
    final suscripcion = push.cierresEnPrimerPlano.listen(cierres.add);

    push.emitirCierre(const CierreAviso(alertaId: _uuid));
    await Future<void>.delayed(Duration.zero);

    expect(cierres.single.alertaId, _uuid);
    await suscripcion.cancel();
    await push.cerrar();
  });
}
