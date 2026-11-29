// G-02 (LOGIC-02 · C-L02-4): apertura pendiente y decisión de ruta.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/comun/rutas/apertura_pendiente.dart';
import 'package:safelink/presentacion/comun/rutas/app_routes.dart';

import 'espias.dart';

void main() {
  const id = 'alt-1';

  group('ResolverApertura', () {
    test('un guardia desbloqueado va al detalle', () {
      final destino = ResolverApertura.destino(
        usuario: usuarioPrueba(rol: RolUsuario.guardia),
        bloqueado: false,
        alertaId: id,
      );

      expect(destino, AppRoutes.guardAlertDetail(id));
    });

    test('sin sesión devuelve null sin descartar', () {
      final destino = ResolverApertura.destino(usuario: null, bloqueado: false, alertaId: id);

      expect(destino, isNull);
      expect(ResolverApertura.debeDescartar(null), isFalse);
    });

    test('con el teléfono bloqueado no navega', () {
      final destino = ResolverApertura.destino(
        usuario: usuarioPrueba(rol: RolUsuario.guardia),
        bloqueado: true,
        alertaId: id,
      );

      expect(destino, isNull);
      expect(ResolverApertura.debeDescartar(usuarioPrueba(rol: RolUsuario.guardia)), isFalse);
    });

    test('otro rol se descarta', () {
      for (final rol in [RolUsuario.admin, RolUsuario.usuarioProtegido]) {
        final usuario = usuarioPrueba(rol: rol);
        expect(ResolverApertura.destino(usuario: usuario, bloqueado: false, alertaId: id), isNull);
        expect(ResolverApertura.debeDescartar(usuario), isTrue);
      }
    });
  });

  group('AperturaPendiente', () {
    test('un id nuevo reemplaza al anterior', () {
      final apertura = AperturaPendiente();
      apertura.guardar('alt-1');
      apertura.guardar('alt-2');

      expect(apertura.alertaId, 'alt-2');
    });

    test('tomar entrega una sola vez y limpia', () {
      final apertura = AperturaPendiente();
      apertura.guardar('alt-1');

      expect(apertura.tomar(), 'alt-1');
      expect(apertura.tomar(), isNull);
      expect(apertura.alertaId, isNull);
    });

    test('limpiar descarta sin entregar', () {
      final apertura = AperturaPendiente();
      apertura.guardar('alt-1');

      apertura.limpiar();

      expect(apertura.alertaId, isNull);
      expect(apertura.tomar(), isNull);
    });

    test('avisa a sus oyentes cuando cambia', () {
      final apertura = AperturaPendiente();
      var avisos = 0;
      apertura.addListener(() => avisos++);

      apertura.guardar('alt-1');
      apertura.guardar('alt-1');
      apertura.tomar();

      expect(avisos, 2);
    });
  });
}
