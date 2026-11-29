// G-02 (UI-03 · criterios 1 a 5, 8 y 11): banners de permisos y batería, revisión al volver,
// detalle no disponible y retiro de notificación desde el banner entrante.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:safelink/datos/avisos_push.dart';
import 'package:safelink/datos/datos_semilla.dart';
import 'package:safelink/datos/memoria_alerta_guardia_repository.dart';
import 'package:safelink/datos/memoria_auth_repository.dart';
import 'package:safelink/datos/memoria_base_datos.dart';
import 'package:safelink/datos/memoria_sesion_guardada.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/comun/rutas/app_routes.dart';
import 'package:safelink/presentacion/comun/tema/theme.dart';
import 'package:safelink/presentacion/guardia/detalle_alerta_page.dart';
import 'package:safelink/presentacion/guardia/detalle_alerta_view_model.dart';
import 'package:safelink/presentacion/guardia/listado_alertas_page.dart';
import 'package:safelink/presentacion/guardia/listado_alertas_view_model.dart';
import 'package:safelink/presentacion/sesion/sesion_view_model.dart';

void main() {
  setUpAll(AppTypography.useSystemFontForTests);

  Future<({
    MemoriaBaseDatos db,
    SesionViewModel sesion,
    MemoriaAlertaGuardiaRepository repoGuardia,
  })> prepararGuardia() async {
    final db = MemoriaBaseDatos(latencia: Duration.zero);
    addTearDown(db.dispose);
    final auth = MemoriaAuthRepository(db);
    final sesion = SesionViewModel(auth, MemoriaSesionGuardada());
    await sesion.iniciarSesion('guardia@safelink.mx', DatosSemilla.contrasena);
    return (
      db: db,
      sesion: sesion,
      repoGuardia: MemoriaAlertaGuardiaRepository(db),
    );
  }

  Widget montarListado(
    ListadoAlertasViewModel vm, {
    void Function(String ruta)? onPush,
  }) {
    final router = GoRouter(
      initialLocation: AppRoutes.guardAlerts,
      routes: [
        GoRoute(
          path: AppRoutes.guardAlerts,
          builder: (_, __) => ListadoAlertasPage(viewModel: vm),
        ),
        GoRoute(
          path: '/guard/incoming/:id',
          builder: (_, state) {
            onPush?.call(state.uri.toString());
            return Scaffold(body: Text('Detalle entrante ${state.pathParameters['id']}'));
          },
        ),
      ],
    );
    return MaterialApp.router(
      theme: AppTheme.dark(),
      routerConfig: router,
    );
  }

  testWidgets('criterio 1: notificaciones denegadas muestra banner y abre ajustes', (tester) async {
    final env = await prepararGuardia();
    final notificaciones = NotificacionesAlertaSimuladas(
      estadoActual: const EstadoAvisos(
        notificaciones: PermisoAviso.denegado,
        pantallaCompleta: PermisoAviso.concedido,
        bateria: PermisoAviso.concedido,
      ),
    );
    final vm = ListadoAlertasViewModel(
      env.repoGuardia,
      env.sesion,
      notificaciones: notificaciones,
      push: AvisosPushSimulados(),
    );

    await tester.pumpWidget(montarListado(vm));
    await tester.pumpAndSettle();

    expect(find.text('Notificaciones desactivadas'), findsOneWidget);
    expect(find.text('Sin este permiso no te llegarán alertas con la app cerrada.'), findsOneWidget);
    expect(find.text('Abrir ajustes'), findsOneWidget);

    await tester.tap(find.text('Abrir ajustes'));
    await tester.pump();

    expect(notificaciones.ajustesNotificaciones, 1);
    expect(notificaciones.ajustesPantallaCompleta, 0);
  });

  testWidgets('criterio 2: pantalla completa denegada muestra explicación de Ajustes', (tester) async {
    final env = await prepararGuardia();
    final notificaciones = NotificacionesAlertaSimuladas(
      estadoActual: const EstadoAvisos(
        notificaciones: PermisoAviso.concedido,
        pantallaCompleta: PermisoAviso.denegado,
        bateria: PermisoAviso.concedido,
      ),
    );
    final vm = ListadoAlertasViewModel(
      env.repoGuardia,
      env.sesion,
      notificaciones: notificaciones,
      push: AvisosPushSimulados(),
    );

    await tester.pumpWidget(montarListado(vm));
    await tester.pumpAndSettle();

    expect(find.text('Activa las alertas a pantalla completa'), findsOneWidget);
    expect(
      find.text(
        'Android pide activarlo a mano: en Ajustes, entra a «Notificaciones de pantalla completa» y activa SafeLink. Así la alerta se ve aunque el teléfono esté bloqueado.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Abrir ajustes'));
    await tester.pump();

    expect(notificaciones.ajustesPantallaCompleta, 1);
    expect(notificaciones.ajustesNotificaciones, 0);
  });

  testWidgets('ambos denegados muestra el texto de notificaciones', (tester) async {
    final env = await prepararGuardia();
    final notificaciones = NotificacionesAlertaSimuladas(
      estadoActual: const EstadoAvisos(
        notificaciones: PermisoAviso.denegado,
        pantallaCompleta: PermisoAviso.denegado,
        bateria: PermisoAviso.concedido,
      ),
    );
    final vm = ListadoAlertasViewModel(
      env.repoGuardia,
      env.sesion,
      notificaciones: notificaciones,
      push: AvisosPushSimulados(),
    );

    await tester.pumpWidget(montarListado(vm));
    await tester.pumpAndSettle();

    expect(find.text('Notificaciones desactivadas'), findsOneWidget);
    expect(find.text('Sin este permiso no te llegarán alertas con la app cerrada.'), findsOneWidget);
    expect(find.text('Activa las alertas a pantalla completa'), findsNothing);

    await tester.tap(find.text('Abrir ajustes'));
    await tester.pump();

    expect(notificaciones.ajustesNotificaciones, 1);
    expect(notificaciones.ajustesPantallaCompleta, 0);
  });

  testWidgets('criterio 3: todo concedido o noAplica no muestra banners', (tester) async {
    final env = await prepararGuardia();
    final notificaciones = NotificacionesAlertaSimuladas(
      estadoActual: const EstadoAvisos(
        notificaciones: PermisoAviso.concedido,
        pantallaCompleta: PermisoAviso.concedido,
        bateria: PermisoAviso.concedido,
      ),
    );
    final vmConcedido = ListadoAlertasViewModel(
      env.repoGuardia,
      env.sesion,
      notificaciones: notificaciones,
      push: AvisosPushSimulados(),
    );

    await tester.pumpWidget(montarListado(vmConcedido));
    await tester.pumpAndSettle();

    expect(find.text('Notificaciones desactivadas'), findsNothing);
    expect(find.text('Activa las alertas a pantalla completa'), findsNothing);
    expect(find.text('Ahorro de batería activo'), findsNothing);

    final vmSinPush = ListadoAlertasViewModel(
      env.repoGuardia,
      env.sesion,
      notificaciones: NotificacionesAlertaSimuladas(
        estadoActual: const EstadoAvisos(
          notificaciones: PermisoAviso.denegado,
          pantallaCompleta: PermisoAviso.denegado,
          bateria: PermisoAviso.denegado,
        ),
      ),
      push: const AvisosPushApagados(),
    );

    await tester.pumpWidget(montarListado(vmSinPush));
    await tester.pumpAndSettle();

    expect(find.text('Notificaciones desactivadas'), findsNothing);
    expect(find.text('Activa las alertas a pantalla completa'), findsNothing);
    expect(find.text('Ahorro de batería activo'), findsNothing);
  });

  testWidgets('criterio 4: al volver a primer plano revisa avisos y quita el banner', (tester) async {
    final env = await prepararGuardia();
    final notificaciones = NotificacionesAlertaSimuladas(
      estadoActual: const EstadoAvisos(
        notificaciones: PermisoAviso.denegado,
        pantallaCompleta: PermisoAviso.concedido,
        bateria: PermisoAviso.concedido,
      ),
    );
    final vm = ListadoAlertasViewModel(
      env.repoGuardia,
      env.sesion,
      notificaciones: notificaciones,
      push: AvisosPushSimulados(),
    );

    await tester.pumpWidget(montarListado(vm));
    await tester.pumpAndSettle();
    expect(find.text('Notificaciones desactivadas'), findsOneWidget);

    notificaciones.estadoActual = const EstadoAvisos(
      notificaciones: PermisoAviso.concedido,
      pantallaCompleta: PermisoAviso.concedido,
      bateria: PermisoAviso.concedido,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Notificaciones desactivadas'), findsNothing);
  });

  testWidgets('criterio 5: detalle no disponible muestra mensaje y Volver a alertas sin Reintentar', (tester) async {
    final env = await prepararGuardia();
    final vm = DetalleAlertaViewModel(
      env.repoGuardia,
      'alerta-inexistente',
      config: Configuracion.porDefecto,
    );

    final router = GoRouter(
      initialLocation: AppRoutes.guardAlertDetail('alerta-inexistente'),
      routes: [
        GoRoute(
          path: AppRoutes.guardAlerts,
          builder: (_, __) => const Scaffold(body: Text('Listado de alertas')),
        ),
        GoRoute(
          path: '/guard/alerts/:id',
          builder: (_, __) => DetalleAlertaPage(viewModel: vm),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(theme: AppTheme.dark(), routerConfig: router));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.event_busy_rounded), findsOneWidget);
    expect(find.text('Esta alerta ya no está disponible'), findsOneWidget);
    expect(find.text('Otro guardia la tomó o ya se cerró.'), findsOneWidget);
    expect(find.text('Volver a alertas'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);

    await tester.tap(find.text('Volver a alertas'));
    await tester.pumpAndSettle();

    expect(find.text('Listado de alertas'), findsOneWidget);
  });

  testWidgets('criterio 8: Ver en banner entrante retira la notificación y navega; Ocultar no retira', (tester) async {
    final env = await prepararGuardia();
    final notificaciones = NotificacionesAlertaSimuladas();
    final vm = ListadoAlertasViewModel(
      env.repoGuardia,
      env.sesion,
      notificaciones: notificaciones,
      push: AvisosPushSimulados(),
    );

    String? rutaAbierta;
    await tester.pumpWidget(montarListado(vm, onPush: (r) => rutaAbierta = r));
    await tester.pumpAndSettle();

    // Emitir una alerta nueva en la zona del guardia para activar el banner entrante.
    final primera = Alerta(
      id: 'alt-nueva-1',
      usuarioId: 'usr-1',
      nombreUsuario: 'Rosa María Díaz',
      estado: EstadoAlerta.buscando,
      metodo: MetodoDisparo.toque,
      disparadaEn: DateTime.now(),
      ubicacion: DatosSemilla.centroEmilianoZapata,
    );
    env.db.alertas.add(primera);
    env.db.avisar();
    await tester.pumpAndSettle();

    expect(find.text('Alerta entrante'), findsOneWidget);
    await tester.tap(find.text('Ocultar aviso'));
    await tester.pumpAndSettle();

    expect(notificaciones.retiradas, isEmpty);
    expect(find.text('Alerta entrante'), findsNothing);

    // Una segunda alerta nueva: tocar "Ver" sí retira la notificación y navega al detalle.
    final segunda = Alerta(
      id: 'alt-nueva-2',
      usuarioId: 'usr-2',
      nombreUsuario: 'Fernanda Morales Gil',
      estado: EstadoAlerta.buscando,
      metodo: MetodoDisparo.dobleClicVolumen,
      disparadaEn: DateTime.now(),
      ubicacion: DatosSemilla.centroEmilianoZapata,
    );
    env.db.alertas.add(segunda);
    env.db.avisar();
    await tester.pumpAndSettle();

    expect(find.text('Alerta entrante'), findsOneWidget);
    await tester.tap(find.text('Ver'));
    await tester.pumpAndSettle();

    expect(notificaciones.retiradas, contains(segunda.id));
    expect(notificaciones.retiradas, isNot(contains(primera.id)));
    expect(rutaAbierta, AppRoutes.guardIncoming(segunda.id));
  });

  testWidgets('criterio 11: banner de ahorro de batería abre ajustes, convive con permisos y desaparece al volver', (tester) async {
    final env = await prepararGuardia();
    final notificaciones = NotificacionesAlertaSimuladas(
      estadoActual: const EstadoAvisos(
        notificaciones: PermisoAviso.denegado,
        pantallaCompleta: PermisoAviso.concedido,
        bateria: PermisoAviso.denegado,
      ),
    );
    final vm = ListadoAlertasViewModel(
      env.repoGuardia,
      env.sesion,
      notificaciones: notificaciones,
      push: AvisosPushSimulados(),
    );

    await tester.pumpWidget(montarListado(vm));
    await tester.pumpAndSettle();

    expect(find.text('Notificaciones desactivadas'), findsOneWidget);
    expect(find.text('Ahorro de batería activo'), findsOneWidget);
    expect(
      find.text('El sistema puede retrasar las alertas. En Ajustes, quita a SafeLink de la optimización de batería.'),
      findsOneWidget,
    );

    // El segundo botón "Abrir ajustes" corresponde al banner de batería (debajo del de permisos).
    await tester.tap(find.text('Abrir ajustes').at(1));
    await tester.pump();
    expect(notificaciones.ajustesBateria, 1);

    notificaciones.estadoActual = const EstadoAvisos(
      notificaciones: PermisoAviso.denegado,
      pantallaCompleta: PermisoAviso.concedido,
      bateria: PermisoAviso.concedido,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Ahorro de batería activo'), findsNothing);
    expect(find.text('Notificaciones desactivadas'), findsOneWidget);
  });
}
