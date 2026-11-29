// G-02 (LOGIC-02 · criterio 13): apertura en frío con el router real, login → detalle → atrás.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/datos/pantalla_bloqueo.dart';
import 'package:safelink/main.dart';
import 'package:safelink/presentacion/comun/rutas/app_router.dart';
import 'package:safelink/presentacion/comun/tema/theme.dart';

void main() {
  setUpAll(AppTypography.useSystemFontForTests);

  Future<Dependencias> armar(
    WidgetTester tester, {
    String? tocada,
    bool bloqueada = false,
  }) async {
    tester.view.physicalSize = const Size(1800, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final deps = Dependencias.crear(
      usarNube: false,
      notificaciones: NotificacionesAlertaSimuladas(tocadaInicial: tocada),
      pantallaBloqueo: PantallaBloqueoSimulada(bloqueada: bloqueada),
    );
    await deps.coordinadorAvisos.iniciar();
    return deps;
  }

  Future<void> entrar(WidgetTester tester, String correo) async {
    await tester.enterText(find.byType(TextFormField).at(0), correo);
    await tester.enterText(find.byType(TextFormField).at(1), 'SafeLink1');
    await tester.tap(find.text('Iniciar sesión'));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('en frío: login → detalle → atrás → listado', (tester) async {
    final deps = await armar(tester, tocada: 'alt-102');
    final router = crearRouter(deps.sesion, deps.fabrica);

    await tester.pumpWidget(SafeLinkApp(dependencias: deps, router: router, simular: false));
    await tester.pumpAndSettle();

    expect(find.text('Bienvenido de nuevo'), findsOneWidget);

    await entrar(tester, 'guardia@safelink.mx');

    expect(find.text('Aceptar alerta'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Alertas cercanas'), findsWidgets);
  });

  testWidgets('con el teléfono bloqueado no navega hasta que el guardia desbloquea', (tester) async {
    final deps = await armar(tester, tocada: 'alt-102', bloqueada: true);
    await tester.runAsync(() => deps.sesion.iniciarSesion('guardia@safelink.mx', 'SafeLink1'));
    final router = crearRouter(deps.sesion, deps.fabrica);

    await tester.pumpWidget(SafeLinkApp(dependencias: deps, router: router, simular: false));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(deps.alarma.activa, isTrue);
    expect(deps.apertura.alertaId, isNull);
    expect(find.text('Aceptar alerta'), findsNothing);

    await deps.alarma.verAlerta();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.text('Aceptar alerta'), findsOneWidget);
    expect(deps.alarma.activa, isFalse);
  });
}
