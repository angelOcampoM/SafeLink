// G-02 (UI-03 · criterios 9 y 10 · R2 · D23): vista neutra sobre el bloqueo sin datos personales,
// Offstage + TickerMode sobre el router, botón atrás retenido y desbloqueo desde "Ver alerta".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/datos_semilla.dart';
import 'package:safelink/datos/memoria_admin_repository.dart';
import 'package:safelink/datos/memoria_alerta_guardia_repository.dart';
import 'package:safelink/datos/memoria_alerta_usuario_repository.dart';
import 'package:safelink/datos/memoria_auth_repository.dart';
import 'package:safelink/datos/memoria_base_datos.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/datos/pantalla_bloqueo.dart';
import 'package:safelink/main.dart';
import 'package:safelink/presentacion/comun/rutas/app_router.dart';
import 'package:safelink/presentacion/comun/tema/theme.dart';
import 'package:safelink/presentacion/guardia/detalle_alerta_page.dart';
import 'package:safelink/presentacion/guardia/widgets/vista_alarma_bloqueo.dart';

void main() {
  setUpAll(AppTypography.useSystemFontForTests);

  Dependencias crearDependencias({
    String? tocada,
    required PantallaBloqueoSimulada bloqueo,
  }) {
    final db = MemoriaBaseDatos(latencia: Duration.zero);
    addTearDown(db.dispose);
    return Dependencias(
      auth: MemoriaAuthRepository(db),
      alertasUsuario: MemoriaAlertaUsuarioRepository(db),
      alertasGuardia: MemoriaAlertaGuardiaRepository(db),
      admin: MemoriaAdminRepository(db),
      notificaciones: NotificacionesAlertaSimuladas(tocadaInicial: tocada),
      pantallaBloqueo: bloqueo,
    );
  }

  testWidgets('criterio 9: alarma activa oculta el detalle en Offstage + TickerMode, sin datos en semántica y retiene atrás', (tester) async {
    tester.view.physicalSize = const Size(1800, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final bloqueo = PantallaBloqueoSimulada(bloqueada: false, resultadoDesbloquear: true);
    final deps = crearDependencias(tocada: 'alt-102', bloqueo: bloqueo);
    await deps.sesion.iniciarSesion('guardia@safelink.mx', DatosSemilla.contrasena);
    await deps.coordinadorAvisos.iniciar();
    final router = crearRouter(deps.sesion, deps.fabrica);

    await tester.pumpWidget(SafeLinkApp(dependencias: deps, router: router, simular: false));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Con la alarma inactiva, el detalle está abierto y expone el nombre en la semántica.
    final detalle = await deps.alertasGuardia.obtenerAlerta('alt-102');
    final nombre = detalle.nombreUsuario!;
    final telefono = detalle.telefonoUsuario!;
    final h = tester.ensureSemantics();
    try {
      expect(find.byType(DetalleAlertaPage), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(RegExp.escape(nombre))), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Aceptar alerta')), findsWidgets);

      final uriAntes = router.routerDelegate.currentConfiguration.uri;
      final stateDetalleAntes = tester.state(find.byType(DetalleAlertaPage));

      // Activar la alarma sobre el bloqueo.
      deps.alarma.activar('alt-102');
      await tester.pump();

      expect(find.byType(VistaAlarmaBloqueo), findsOneWidget);
      expect(find.text('Alerta de emergencia cerca de ti'), findsOneWidget);
      expect(find.text('Desbloquea el teléfono para ver los detalles.'), findsOneWidget);
      expect(find.text('Ver alerta'), findsOneWidget);

      // Ningún dato personal ni del detalle aparece en el árbol de semántica.
      expect(find.bySemanticsLabel(RegExp(RegExp.escape(nombre))), findsNothing);
      expect(find.bySemanticsLabel(RegExp(RegExp.escape(telefono.substring(telefono.length - 4)))), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Aceptar alerta')), findsNothing);
      expect(tester.getSemantics(find.text('Ver alerta')), isNotNull);

      // El subárbol del router sigue montado bajo Offstage(offstage: true) y TickerMode(enabled: false).
      final detalleOculto = find.byType(DetalleAlertaPage, skipOffstage: false);
      expect(detalleOculto, findsOneWidget);
      final offstage = tester.widgetList<Offstage>(
        find.ancestor(of: detalleOculto, matching: find.byType(Offstage, skipOffstage: false)),
      );
      expect(offstage.any((w) => w.offstage), isTrue);
      final tickers = tester.widgetList<TickerMode>(
        find.ancestor(of: detalleOculto, matching: find.byType(TickerMode, skipOffstage: false)),
      );
      expect(tickers.any((w) => !w.enabled), isTrue);

      // El botón atrás no cierra la alarma ni cambia la ruta del router por debajo.
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(VistaAlarmaBloqueo), findsOneWidget);
      expect(router.routerDelegate.currentConfiguration.uri, uriAntes);

      // Al desactivar la alarma, el mismo detalle vuelve sin haberse desmontado.
      await deps.alarma.desactivar();
      await tester.pump();

      expect(find.byType(VistaAlarmaBloqueo), findsNothing);
      expect(find.byType(DetalleAlertaPage), findsOneWidget);
      expect(identical(tester.state(find.byType(DetalleAlertaPage)), stateDetalleAntes), isTrue);
    } finally {
      h.dispose();
    }
  });

  testWidgets('criterio 10: Ver alerta quita la vista si desbloquea y la mantiene si no desbloquea', (tester) async {
    tester.view.physicalSize = const Size(1800, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final bloqueo = PantallaBloqueoSimulada(bloqueada: true, resultadoDesbloquear: false);
    final deps = crearDependencias(tocada: 'alt-102', bloqueo: bloqueo);
    await deps.sesion.iniciarSesion('guardia@safelink.mx', DatosSemilla.contrasena);
    await deps.coordinadorAvisos.iniciar();
    final router = crearRouter(deps.sesion, deps.fabrica);

    await tester.pumpWidget(SafeLinkApp(dependencias: deps, router: router, simular: false));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(VistaAlarmaBloqueo), findsOneWidget);

    // Si desbloquear devuelve false, la vista sigue igual.
    await tester.tap(find.text('Ver alerta'));
    await tester.pump();
    expect(find.byType(VistaAlarmaBloqueo), findsOneWidget);
    expect(deps.alarma.activa, isTrue);

    // Si desbloquear devuelve true, quita la vista y abre el detalle.
    bloqueo.resultadoDesbloquear = true;
    await tester.tap(find.text('Ver alerta'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.byType(VistaAlarmaBloqueo), findsNothing);
    expect(deps.alarma.activa, isFalse);
    expect(find.text('Aceptar alerta'), findsOneWidget);
  });
}
