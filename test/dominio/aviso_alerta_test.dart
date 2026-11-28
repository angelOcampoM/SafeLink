// G-02 · lectura del payload del push y id de notificación (C-L01-2 · DEC-08 · DEC-10).
// Correcciones A y E: `expiresAt` es solo informativo y `validForSeconds` se lee como duración.
// El aviso se acepta siempre que el tipo, el id y la urgencia sean válidos: nunca se descarta con
// el reloj del teléfono.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/dominio/aviso_alerta.dart';

const _uuid = '3f2b8c1e-9a4d-4b6e-8f01-2c3d4e5f6a7b';
const _otroUuid = '00000000-0000-4000-8000-000000000001';
const _expira = '2026-11-28T18:05:00.000Z';

/// El `data` que arma el backend (`buildPushData`, LOGIC-05).
Map<String, Object?> _payload([Map<String, Object?> extra = const {}]) => {
      'type': 'alert',
      'alertId': _uuid,
      'urgent': 'true',
      ...extra,
    };

void main() {
  group('AvisoAlerta.desdeDatos', () {
    test('acepta el payload exacto del backend y lee los dos campos nuevos', () {
      final aviso = AvisoAlerta.desdeDatos(
        _payload({'expiresAt': _expira, 'validForSeconds': '87'}),
      );

      expect(aviso?.alertaId, _uuid);
      expect(aviso?.urgente, isTrue);
      expect(aviso?.validoPor, const Duration(seconds: 87));
      expect(aviso?.expiraEn, DateTime.utc(2026, 11, 28, 18, 5));
      expect(aviso?.expiraEn?.isUtc, isTrue);
    });

    test('sin validForSeconds ni expiresAt (backend sin LOGIC-05) los dos quedan en null', () {
      final aviso = AvisoAlerta.desdeDatos(_payload());

      expect(aviso, isNotNull);
      expect(aviso?.validoPor, isNull);
      expect(aviso?.expiraEn, isNull);
    });

    test('un validForSeconds inválido deja validoPor en null y el aviso se acepta (6c)', () {
      for (final valor in <Object?>['', '0', '-5', 'abc', '1.5', '  ', 90, null]) {
        final aviso = AvisoAlerta.desdeDatos(_payload({'validForSeconds': valor}));
        expect(aviso, isNotNull, reason: '$valor');
        expect(aviso?.validoPor, isNull, reason: '$valor');
      }
    });

    test('acepta validForSeconds con espacios y el 1 como mínimo', () {
      expect(AvisoAlerta.desdeDatos(_payload({'validForSeconds': ' 90 '}))?.validoPor, const Duration(seconds: 90));
      expect(AvisoAlerta.desdeDatos(_payload({'validForSeconds': '1'}))?.validoPor, const Duration(seconds: 1));
    });

    test('un expiresAt mal formado o ausente deja expiraEn en null y el aviso se acepta (6c)', () {
      for (final valor in <Object?>['', 'mañana', 'no-es-una-fecha', '2026-11', 123, null]) {
        final aviso = AvisoAlerta.desdeDatos(_payload({'expiresAt': valor}));
        expect(aviso, isNotNull, reason: '$valor');
        expect(aviso?.expiraEn, isNull, reason: '$valor');
      }
    });

    test('un expiresAt en el pasado se acepta: no hay vencidoEn (auditoría A)', () {
      final aviso = AvisoAlerta.desdeDatos(
        _payload({
          'expiresAt': '2020-01-01T00:00:00.000Z',
          'validForSeconds': '90',
        }),
      );

      expect(aviso, isNotNull);
      expect(aviso?.expiraEn?.isBefore(DateTime.now().toUtc()), isTrue);
      // El aviso dura lo que le quedaba en el servidor, no lo que diga el reloj del teléfono.
      expect(aviso?.validoPor, const Duration(seconds: 90));
    });

    test('rechaza otro tipo de mensaje', () {
      expect(AvisoAlerta.desdeDatos({'type': 'alert_closed', 'alertId': _uuid}), isNull);
      expect(AvisoAlerta.desdeDatos({'alertId': _uuid, 'urgent': 'true'}), isNull);
    });

    test('rechaza un alertId vacío o que no es UUID', () {
      for (final id in ['', 'alt-1', '123', '$_uuid-extra', '3f2b8c1e-9a4d-4b6e-8f01-2c3d4e5f6a7']) {
        expect(AvisoAlerta.desdeDatos({'type': 'alert', 'alertId': id, 'urgent': 'true'}), isNull, reason: id);
      }
    });

    test('acepta el UUID en mayúsculas', () {
      expect(AvisoAlerta.desdeDatos({'type': 'alert', 'alertId': _uuid.toUpperCase(), 'urgent': 'false'}), isNotNull);
    });

    test('rechaza un urgent que no sea el texto true o false', () {
      expect(AvisoAlerta.desdeDatos({'type': 'alert', 'alertId': _uuid}), isNull);
      expect(AvisoAlerta.desdeDatos({'type': 'alert', 'alertId': _uuid, 'urgent': 'yes'}), isNull);
      expect(AvisoAlerta.desdeDatos({'type': 'alert', 'alertId': _uuid, 'urgent': true}), isNull);
    });
  });

  group('CierreAviso.desdeDatos (DEC-10)', () {
    test('acepta el cierre con el id de la alerta', () {
      final cierre = CierreAviso.desdeDatos({'type': 'alert_closed', 'alertId': _uuid});

      expect(cierre?.alertaId, _uuid);
      expect(cierre?.idNotificacion, idNotificacionDe(_uuid));
    });

    test('rechaza otro tipo y un id que no es UUID', () {
      expect(CierreAviso.desdeDatos({'type': 'alert', 'alertId': _uuid}), isNull);
      expect(CierreAviso.desdeDatos({'type': 'alert_closed', 'alertId': 'alt-1'}), isNull);
      expect(CierreAviso.desdeDatos({'type': 'alert_closed'}), isNull);
    });
  });

  group('idNotificacion', () {
    test('es estable y está en el rango de 31 bits', () {
      const aviso = AvisoAlerta(alertaId: _uuid, urgente: false);

      expect(aviso.idNotificacion, 1365364609);
      expect(aviso.idNotificacion, idNotificacionDe(_uuid));
      expect(aviso.idNotificacion, inInclusiveRange(0, 0x7fffffff));
    });

    test('valores conocidos y distintos entre ids', () {
      expect(idNotificacionDe(_uuid), 1365364609);
      expect(idNotificacionDe(_otroUuid), 1332755874);
      expect(idNotificacionDe('ffffffff-ffff-ffff-ffff-ffffffffffff'), 654879633);
      expect(idNotificacionDe(_uuid), isNot(idNotificacionDe(_otroUuid)));
    });

    test('no depende de String.hashCode', () {
      // Dos lecturas distintas del mismo texto dan el mismo número.
      expect(idNotificacionDe(_uuid), idNotificacionDe(_uuid.trim()));
    });
  });
}
