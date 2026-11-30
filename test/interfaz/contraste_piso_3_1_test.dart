// Piso de contraste 3:1 para texto e íconos (decisión del dueño, 29/11/2026).
// Cada texto e ícono se mide con su color real contra el fondo que de verdad hay detrás: el del estilo
// resuelto y el de las capas pintadas por sus ancestros (Material, DecoratedBox, ColoredBox, Scaffold).
// No se muestrea ningún píxel. Por debajo de 3:1 es un defecto; de 3:1 en adelante el diseño se acepta.
// Con CONTRASTE_INFORME=<ruta> escribe además la lista de elementos entre 3:1 y 4.5:1.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:safelink/datos/avisos_push.dart';
import 'package:safelink/datos/datos_semilla.dart';
import 'package:safelink/datos/memoria_admin_repository.dart';
import 'package:safelink/datos/memoria_alerta_guardia_repository.dart';
import 'package:safelink/datos/memoria_alerta_usuario_repository.dart';
import 'package:safelink/datos/memoria_auth_repository.dart';
import 'package:safelink/datos/memoria_base_datos.dart';
import 'package:safelink/datos/memoria_sesion_guardada.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/main.dart';
import 'package:safelink/presentacion/comun/rutas/app_routes.dart';
import 'package:safelink/presentacion/comun/tema/theme.dart';
import 'package:safelink/presentacion/guardia/listado_alertas_page.dart';
import 'package:safelink/presentacion/guardia/listado_alertas_view_model.dart';
import 'package:safelink/presentacion/comun/widgets/widgets.dart';
import 'package:safelink/presentacion/guardia/widgets/widgets_guardia.dart';
import 'package:safelink/presentacion/sesion/sesion_view_model.dart';

import 'soporte/contraste.dart';

typedef _Montar = Future<void> Function(WidgetTester tester);

Future<void> _bombear(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Alerta _alerta({
  MetodoDisparo metodo = MetodoDisparo.toque,
  EstadoAlerta estado = EstadoAlerta.buscando,
  PuntoGeo? ubicacion,
  int? rumbo,
}) =>
    Alerta(
      id: 'alt-x',
      usuarioId: 'usr-1',
      nombreUsuario: 'Rosa María Díaz Hernández',
      telefonoUsuario: '7771234567',
      estado: estado,
      metodo: metodo,
      disparadaEn: DateTime(2026, 11, 28, 10, 30),
      ubicacion: ubicacion,
      rumbo: rumbo,
    );

Widget _app(Widget home) => MaterialApp(theme: AppTheme.dark(), home: home);

/// Cuerpo de una pantalla del guardia dentro de un Scaffold con barra, como lo pintan las páginas.
_Montar _cuerpo(Widget Function() cuerpo) => (tester) async {
      await tester.pumpWidget(_app(Scaffold(appBar: AppBar(title: const Text('En camino')), body: cuerpo())));
      await _bombear(tester);
    };

/// Lista con el relleno de pantalla, como en NavegacionPage y DetalleAlertaPage.
_Montar _enLista(List<Widget> Function() hijos) => _cuerpo(() => ListView(padding: AppSpacing.screen, children: hijos()));

Future<Dependencias> _abrirComoGuardia(WidgetTester tester, String ruta) async {
  final db = MemoriaBaseDatos(latencia: Duration.zero);
  addTearDown(db.dispose);
  final deps = Dependencias(
    auth: MemoriaAuthRepository(db),
    alertasUsuario: MemoriaAlertaUsuarioRepository(db),
    alertasGuardia: MemoriaAlertaGuardiaRepository(db),
    admin: MemoriaAdminRepository(db),
  );
  await deps.sesion.iniciarSesion('guardia@safelink.mx', DatosSemilla.contrasena);

  // La app abre en el inicio del guardia (TarjetaTurno, con el InfoRow compartido). Para que sus
  // desbordes a 320 px y escala 2.0 no se cuenten como de la pantalla medida, se navega con un
  // tamaño y una escala neutros y recién con la pantalla destino sola se aplica el caso.
  final tamano = tester.view.physicalSize;
  final escala = tester.platformDispatcher.textScaleFactor;
  tester.view.physicalSize = const Size(412, 915);
  tester.platformDispatcher.textScaleFactorTestValue = 1.0;
  await tester.pumpWidget(SafeLinkApp(dependencias: deps, simular: false));
  await _bombear(tester);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(ruta);
  await _bombear(tester);
  tester.view.physicalSize = tamano;
  tester.platformDispatcher.textScaleFactorTestValue = escala;
  await _bombear(tester);
  return deps;
}

_Montar _ruta(String ruta) => (tester) async {
      await _abrirComoGuardia(tester, ruta);
    };

Future<void> _montarListadoConAvisos(WidgetTester tester) async {
  final db = MemoriaBaseDatos(latencia: Duration.zero);
  addTearDown(db.dispose);
  final sesion = SesionViewModel(MemoriaAuthRepository(db), MemoriaSesionGuardada());
  await sesion.iniciarSesion('guardia@safelink.mx', DatosSemilla.contrasena);
  final vm = ListadoAlertasViewModel(
    MemoriaAlertaGuardiaRepository(db),
    sesion,
    notificaciones: NotificacionesAlertaSimuladas(
      estadoActual: const EstadoAvisos(
        notificaciones: PermisoAviso.denegado,
        pantallaCompleta: PermisoAviso.concedido,
        bateria: PermisoAviso.denegado,
      ),
    ),
    push: AvisosPushSimulados(),
  );
  await tester.pumpWidget(
    MaterialApp.router(
      theme: AppTheme.dark(),
      routerConfig: GoRouter(
        initialLocation: AppRoutes.guardAlerts,
        routes: [GoRoute(path: AppRoutes.guardAlerts, builder: (_, __) => ListadoAlertasPage(viewModel: vm))],
      ),
    ),
  );
  await _bombear(tester);
}

final _casos = <String, _Montar>{
  // V1, M1, M2
  'VistaAlarmaBloqueo (V1, M1, M2)': (tester) async {
    await tester.pumpWidget(_app(VistaAlarmaBloqueo(onVerAlerta: () {})));
    await _bombear(tester);
  },
  // V2, M6: con distancia y tiempo, y sin ubicación
  'TarjetaUsuarioDistancia con tiempo (V2)': _enLista(
    () => [TarjetaUsuarioDistancia(alerta: _alerta(), distancia: 1500, dentro: false, segundosEstimados: 720)],
  ),
  'TarjetaUsuarioDistancia sin ubicación (V2, M6)': _enLista(
    () => [TarjetaUsuarioDistancia(alerta: _alerta(), distancia: null, dentro: false)],
  ),
  // V4
  'EsperandoConfirmacionView (V4)': _cuerpo(() => const EsperandoConfirmacionView()),
  'AlertaAtendidaView (V4)': _cuerpo(() => AlertaAtendidaView(alerta: _alerta(estado: EstadoAlerta.cerrada), onVolver: () {})),
  'AlertaEscaladaView (V4)': _cuerpo(() => AlertaEscaladaView(alerta: _alerta(estado: EstadoAlerta.escalada), onVolver: () {})),
  'AlertaTerminadaView (V4)': _cuerpo(() => AlertaTerminadaView(alerta: _alerta(estado: EstadoAlerta.sinRespuesta), onVolver: () {})),
  // M7, M8, M9
  'TarjetaDatosAlerta sin ubicación ni rumbo (M7, M9)': _enLista(
    () => [TarjetaDatosAlerta(alerta: _alerta(), ahora: DateTime(2026, 11, 28, 10, 35))],
  ),
  'TarjetaDatosAlerta con distancia y rumbo (M8, M9)': _enLista(
    () => [
      TarjetaDatosAlerta(
        alerta: _alerta(ubicacion: const PuntoGeo(18.85, -99.2), rumbo: 135),
        ahora: DateTime(2026, 11, 28, 10, 35),
        distancia: 850,
      ),
    ],
  ),
  // V3, M10: alt-101 se dispara con doble clic de volumen
  'DetalleAlertaPage doble clic de volumen (V3, M10)': _ruta(AppRoutes.guardAlertDetail('alt-101')),
  // V5
  'DetalleAlertaPage no disponible (V5)': _ruta(AppRoutes.guardAlertDetail('alt-no-existe')),
  // M10
  'NavegacionPage en camino (M10)': _ruta(AppRoutes.guardNavigation('alt-202')),
  // V6: "Llegué" habilitado, como lo pinta NavegacionPage dentro de la geocerca
  'SlButton success "Llegué" habilitado (V6)': _cuerpo(
    () => Padding(
      padding: AppSpacing.screen,
      child: SlButton(
        label: 'Llegué',
        icon: Icons.where_to_vote_rounded,
        variant: SlButtonVariant.success,
        onPressed: () {},
      ),
    ),
  ),
  // M4, M5
  'ListadoAlertasPage con avisos (M4, M5)': _montarListadoConAvisos,
};

const _piso = pisoContraste;
const _deseable = contrasteDeseable;

/// Textos e íconos exentos del piso, medidos solo para el informe.
final _exentos = <String>[];

/// Elementos sobre un degradado, con su peor caso, solo para el informe.
final _degradados = <String>[];

/// Mide todo el texto y los íconos visibles de lo que hay montado.
({List<MedidaContraste> medidas, List<String> sinFondo}) _medir(WidgetTester tester, String pantalla) =>
    medirContraste(find.byType(RichText).evaluate(), pantalla, exentos: _exentos, degradados: _degradados);

Future<void> _abrirComo(WidgetTester tester, String? correo, String ruta, {bool permisosVistos = false}) async {
  final db = MemoriaBaseDatos(latencia: Duration.zero);
  addTearDown(db.dispose);
  final deps = Dependencias(
    auth: MemoriaAuthRepository(db),
    alertasUsuario: MemoriaAlertaUsuarioRepository(db),
    alertasGuardia: MemoriaAlertaGuardiaRepository(db),
    admin: MemoriaAdminRepository(db),
  );
  if (correo != null) await deps.sesion.iniciarSesion(correo, DatosSemilla.contrasena);
  if (permisosVistos) deps.sesion.permisosVistos();
  await tester.pumpWidget(SafeLinkApp(dependencias: deps, simular: false));
  await _bombear(tester);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(ruta);
  await _bombear(tester);
}

Widget _botones() => Padding(
      padding: AppSpacing.screen,
      child: Column(
        children: [
          for (final v in SlButtonVariant.values) ...[
            SlButton(label: v.name, icon: Icons.check, variant: v, onPressed: () {}),
            SlButton(label: '${v.name} deshabilitado', icon: Icons.check, variant: v, onPressed: null),
            SlButton(label: '${v.name} cargando', variant: v, loading: true, onPressed: () {}),
          ],
        ],
      ),
    );

void main() {
  setUpAll(AppTypography.useSystemFontForTests);
  const u = 'usuario@safelink.mx', g = 'guardia@safelink.mx', a = 'admin@safelink.mx';
  final estados = <String, _Montar>{
    ..._casos,
    'SlButton, todas las variantes y estados': _cuerpo(_botones),
    'U login': (t) => _abrirComo(t, null, AppRoutes.login),
    'U registro': (t) => _abrirComo(t, null, AppRoutes.register),
    'U inicio': (t) => _abrirComo(t, u, AppRoutes.userHome),
    'U inicio con permisos vistos (botón SOS)': (t) => _abrirComo(t, u, AppRoutes.userHome, permisosVistos: true),
    'U permisos': (t) => _abrirComo(t, u, AppRoutes.userPermissions),
    'U alerta': (t) => _abrirComo(t, u, AppRoutes.userAlert),
    'U configuración': (t) => _abrirComo(t, u, AppRoutes.userSettings),
    'U bloqueado': (t) => _abrirComo(t, 'bloqueado@safelink.mx', AppRoutes.userBlocked),
    'U historial': (t) => _abrirComo(t, u, AppRoutes.userHistory),
    'G inicio': (t) => _abrirComo(t, g, AppRoutes.guardHome),
    'G alertas': (t) => _abrirComo(t, g, AppRoutes.guardAlerts),
    'G historial': (t) => _abrirComo(t, g, AppRoutes.guardHistory),
    'G entrante alt-101': (t) => _abrirComo(t, g, AppRoutes.guardIncoming('alt-101')),
    'G detalle alt-102': (t) => _abrirComo(t, g, AppRoutes.guardAlertDetail('alt-102')),
    'A dashboard': (t) => _abrirComo(t, a, AppRoutes.adminDashboard),
    'A guardias': (t) => _abrirComo(t, a, AppRoutes.adminGuards),
    'A guardia nuevo': (t) => _abrirComo(t, a, AppRoutes.adminGuardNew),
    'A guardia editar grd-1': (t) => _abrirComo(t, a, AppRoutes.adminGuardEdit('grd-1')),
    'A cobertura grd-1': (t) => _abrirComo(t, a, AppRoutes.adminGuardCoverage('grd-1')),
    'A métricas grd-1': (t) => _abrirComo(t, a, AppRoutes.adminGuardMetrics('grd-1')),
    'A escaladas': (t) => _abrirComo(t, a, AppRoutes.adminEscalated),
    'A escalada detalle alt-301': (t) => _abrirComo(t, a, AppRoutes.adminEscalatedDetail('alt-301')),
    'A historial': (t) => _abrirComo(t, a, AppRoutes.adminHistory),
    'A alerta detalle alt-302': (t) => _abrirComo(t, a, AppRoutes.adminAlertDetail('alt-302')),
    'D guía de estilos': (t) => _abrirComo(t, g, AppRoutes.styleGuide),
  };
  final todas = <MedidaContraste>[];
  var sinFondo = 0;

  for (final e in estados.entries) {
    testWidgets('piso 3:1 en ${e.key}', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await e.value(tester);
      // Un desborde no cambia ningún color: aquí no se mide, lo cubre la matriz de calidad.
      tester.takeException();
      final r = _medir(tester, e.key);
      todas.addAll(r.medidas);
      sinFondo += r.sinFondo.length;
      expect(r.medidas, isNotEmpty, reason: 'no se midió ningún texto ni ícono');
      expect(r.sinFondo, isEmpty, reason: 'sin fondo determinable o sin color (pantalla|causa|texto):\n${r.sinFondo.join('\n')}');
      final bajos = [for (final m in r.medidas) if (m.razon < _piso) m.fila];
      expect(bajos, isEmpty, reason: 'bajo $_piso:1 (pantalla|tipo|texto|razón|color|fondo):\n${bajos.join('\n')}');
    });
  }

  testWidgets('el cálculo falla con un texto bajo 3:1', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _enLista(
      () => [
        const SlCard(child: Text('tenue', style: TextStyle(color: Color(0xFF334155)))),
        const SlCard(child: Text('claro', style: TextStyle(color: AppColors.textPrimary))),
      ],
    )(tester);
    final m = _medir(tester, 'prueba').medidas;
    expect(m.where((x) => x.texto == 'tenue').single.razon, lessThan(_piso));
    expect(m.where((x) => x.texto == 'claro').single.razon, greaterThan(_deseable));
  });

  tearDownAll(() {
    final ruta = Platform.environment['CONTRASTE_INFORME'];
    if (ruta == null) return;
    final unicas = <String, MedidaContraste>{};
    for (final m in todas) {
      if (m.razon >= _piso && m.razon < _deseable) unicas.putIfAbsent('${m.texto}|${m.fg}|${m.bg}', () => m);
    }
    final lista = unicas.values.toList()..sort((x, y) => x.razon.compareTo(y.razon));
    File('$ruta.degradados.txt').writeAsStringSync('${_degradados.join('\n')}\n');
    File('$ruta.exentos.txt').writeAsStringSync('${_exentos.join('\n')}\n');
    File('$ruta.todo.txt').writeAsStringSync('${todas.map((m) => m.fila).join('\n')}\n');
    File(ruta).writeAsStringSync(
      'medidos=${todas.length} sinFondoDeterminable=$sinFondo entre3y4.5=${lista.length}\n${lista.map((m) => m.fila).join('\n')}\n',
    );
  });
}
