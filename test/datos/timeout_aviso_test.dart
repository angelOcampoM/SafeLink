// LOGIC-02 · `timeoutAfter` de la notificación sin mirar el reloj (C-L02-3).
// Criterios 20(d) y 20(e): `validoPor` acotado entre 60 s y `minutosAceptacion`, y `expiraEn`
// sin ninguna influencia (correcciones A y E).
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/dominio/aviso_alerta.dart';

const _uuid = '3f2b8c1e-9a4d-4b6e-8f01-2c3d4e5f6a7b';

AvisoAlerta _aviso({Duration? validoPor, DateTime? expiraEn}) =>
    AvisoAlerta(alertaId: _uuid, urgente: false, validoPor: validoPor, expiraEn: expiraEn);

void main() {
  group('timeoutAfter (20e)', () {
    test('con validoPor usa esa duración, en milisegundos', () {
      expect(
        timeoutAfter(_aviso(validoPor: const Duration(seconds: 90)), minutosAceptacion: 2),
        90000,
      );
    });

    test('menos de 60 s se sube a 60 s', () {
      expect(
        timeoutAfter(_aviso(validoPor: const Duration(seconds: 10)), minutosAceptacion: 2),
        60000,
      );
      expect(timeoutAfter(_aviso(validoPor: Duration.zero), minutosAceptacion: 2), 60000);
    });

    test('más que el tope se baja al tope', () {
      expect(
        timeoutAfter(_aviso(validoPor: const Duration(hours: 1)), minutosAceptacion: 2),
        120000,
      );
    });

    test('sin validoPor se usa minutosAceptacion', () {
      expect(timeoutAfter(_aviso(), minutosAceptacion: 2), 120000);
      expect(timeoutAfter(_aviso(), minutosAceptacion: 5), 300000);
    });

    test('el tope nunca es menor a 60 s', () {
      expect(timeoutAfter(_aviso(), minutosAceptacion: 0), 60000);
    });

    test('expiraEn no interviene: pasado, futuro o null dan lo mismo', () {
      final ahora = DateTime.now().toUtc();
      final casos = [
        _aviso(validoPor: const Duration(seconds: 90)),
        _aviso(
          validoPor: const Duration(seconds: 90),
          expiraEn: ahora.subtract(const Duration(minutes: 10)),
        ),
        _aviso(
          validoPor: const Duration(seconds: 90),
          expiraEn: ahora.add(const Duration(minutes: 10)),
        ),
      ];
      for (final aviso in casos) {
        expect(timeoutAfter(aviso, minutosAceptacion: 2), 90000);
      }
    });
  });

  test('20d · P-21: con el reloj del teléfono adelantado el aviso dura lo del servidor, no 60 s', () {
    // El teléfono va 10 min adelantado, así que para él `expiresAt` ya pasó hace rato.
    final expiraParaElTelefono = DateTime.now().toUtc().subtract(const Duration(minutes: 10));
    final aviso = AvisoAlerta.desdeDatos({
      'type': 'alert',
      'alertId': _uuid,
      'urgent': 'false',
      'expiresAt': expiraParaElTelefono.toIso8601String(),
      'validForSeconds': '90',
    });

    expect(aviso, isNotNull, reason: 'un aviso "vencido" para el teléfono se muestra igual');
    expect(aviso?.expiraEn?.isBefore(DateTime.now().toUtc()), isTrue);
    expect(timeoutAfter(aviso!, minutosAceptacion: 5), 90000);
  });
}
