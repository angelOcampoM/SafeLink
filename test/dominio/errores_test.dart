// C-L01-3b · el 429 lleva la espera del `Retry-After` en el error de dominio.
// Corrección F: el constructor acota `reintentarEn` entre 1 s y 300 s.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/dominio/errores.dart';

void main() {
  group('DemasiadasPeticionesError', () {
    test('por defecto espera 60 s y conserva el código de la API', () {
      final error = DemasiadasPeticionesError();

      expect(error.codigo, 'TOO_MANY_REQUESTS');
      expect(error.reintentarEn, const Duration(seconds: 60));
      expect(error.mensaje, isNotEmpty);
    });

    test('un valor dentro del rango se respeta', () {
      expect(DemasiadasPeticionesError(const Duration(seconds: 30)).reintentarEn, const Duration(seconds: 30));
      expect(DemasiadasPeticionesError(const Duration(seconds: 1)).reintentarEn, const Duration(seconds: 1));
      expect(DemasiadasPeticionesError(const Duration(seconds: 300)).reintentarEn, const Duration(seconds: 300));
    });

    test('86400 s se baja a 300 s y 0 s se sube a 1 s (corrección F)', () {
      expect(DemasiadasPeticionesError(const Duration(seconds: 86400)).reintentarEn, const Duration(seconds: 300));
      expect(DemasiadasPeticionesError(Duration.zero).reintentarEn, const Duration(seconds: 1));
      expect(DemasiadasPeticionesError(const Duration(seconds: -5)).reintentarEn, const Duration(seconds: 1));
    });
  });
}
