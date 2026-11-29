// G-02 (LOGIC-02): detalles de la notificación sin depender del plugin (criterios 1, 2, 20c, 20d y 20e).
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/dominio/aviso_alerta.dart';

void main() {
  const id = '11111111-2222-3333-4444-555555555555';
  const textos = TextosAvisoAlerta();

  test('usa el canal de alarma, el id del aviso y el payload con solo alertaId', () {
    const aviso = AvisoAlerta(alertaId: id, urgente: false, validoPor: Duration(seconds: 90));

    final detalles = detallesNotificacion(aviso, textos, 2);

    expect(detalles.canalId, 'safelink_alertas_guardia_v1');
    expect(detalles.id, idNotificacionDe(id));
    expect(detalles.payload, id);
    expect(detalles.pantallaCompleta, isTrue);
    expect(detalles.audioDeAlarma, isTrue);
    expect(detalles.categoriaAlarma, isTrue);
    expect(detalles.timeoutAfterMs, 90000);
    expect(detalles.titulo, textos.titulo);
    expect(detalles.insistente, isFalse);
  });

  test('un aviso urgente cambia el título y activa la bandera insistente', () {
    const aviso = AvisoAlerta(alertaId: id, urgente: true);

    final detalles = detallesNotificacion(aviso, textos, 5);

    expect(detalles.titulo, textos.tituloUrgente);
    expect(detalles.insistente, isTrue);
    expect(banderaInsistente, 4);
  });

  test('ningún texto ni el payload llevan nombre, teléfono ni coordenadas', () {
    const aviso = AvisoAlerta(alertaId: id, urgente: false);
    final detalles = detallesNotificacion(aviso, textos, 5);
    final textosYPayload = [
      detalles.titulo,
      textos.tituloUrgente,
      detalles.cuerpo,
      textos.nombreCanal,
      textos.descripcionCanal,
      detalles.payload,
    ].join(' ');

    expect(textosYPayload, isNot(contains('Fernanda')));
    expect(textosYPayload, isNot(contains('7771234567')));
    expect(textosYPayload, isNot(contains('18.84')));
    expect(textosYPayload, isNot(contains('-99.18')));
  });

  test('los textos por defecto de la notificación y el canal coinciden con UI-03', () {
    expect(textos.titulo, 'Nueva alerta cerca de ti');
    expect(textos.tituloUrgente, 'Alerta urgente cerca de ti');
    expect(textos.cuerpo, 'Toca para ver el detalle y aceptarla.');
    expect(textos.nombreCanal, 'Alertas de emergencia');
    expect(
      textos.descripcionCanal,
      'Avisos de alertas cercanas. Suenan aunque el teléfono esté en silencio.',
    );
  });

  group('acotado de timeoutAfter (20e)', () {
    DetallesNotificacion conValido(Duration? valido, {DateTime? expira}) => detallesNotificacion(
          AvisoAlerta(alertaId: id, urgente: false, validoPor: valido, expiraEn: expira),
          textos,
          2,
        );

    test('90 s dura lo que le quedaba en el servidor', () {
      expect(conValido(const Duration(seconds: 90)).timeoutAfterMs, 90000);
    });

    test('menos de 60 s se queda en 60 s', () {
      expect(conValido(const Duration(seconds: 10)).timeoutAfterMs, 60000);
    });

    test('más que el tope se queda en el tope', () {
      expect(conValido(const Duration(hours: 1)).timeoutAfterMs, 120000);
    });

    test('sin validoPor usa el tope', () {
      expect(conValido(null).timeoutAfterMs, 120000);
    });

    test('expiraEn no interviene, esté en el pasado, en el futuro o sea null', () {
      final viejo = DateTime.utc(2026, 1, 1);
      final futuro = DateTime.utc(2030, 1, 1);
      final valores = <DateTime?>[viejo, futuro, null];

      for (final expira in valores) {
        final detalles = conValido(const Duration(seconds: 90), expira: expira);
        expect(detalles.timeoutAfterMs, 90000);
      }
    });
  });

  test('con el reloj adelantado el aviso se muestra igual (20d)', () async {
    final notificaciones = NotificacionesAlertaSimuladas();
    final aviso = AvisoAlerta(
      alertaId: id,
      urgente: false,
      validoPor: const Duration(seconds: 90),
      expiraEn: DateTime.utc(2026, 1, 1),
    );

    await notificaciones.mostrar(aviso);

    expect(notificaciones.mostradas, hasLength(1));
    expect(notificaciones.mostradas.single.aviso.alertaId, id);
    expect(detallesNotificacion(aviso, textos, 5).timeoutAfterMs, 90000);
  });

  test('el id de la notificación de un cierre sale del alertaId (20c)', () {
    const cierre = CierreAviso(alertaId: id);

    expect(cierre.idNotificacion, idNotificacionDe(id));
  });
}
