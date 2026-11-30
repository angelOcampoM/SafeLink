// Regresión de calidad visual del guardia en G-02, G-04 y G-06.
// Cada pantalla o widget con un hallazgo V o M de la auditoría se monta en seis tamaños y tres
// escalas de texto: sin desbordes, objetivos táctiles de 48 dp con etiqueta y contraste de texto.
// La app solo tiene tema oscuro (`main.dart` fuerza ThemeMode.dark), así que no hay tema claro que medir.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

const _tamanos = <String, Size>{
  '320x568': Size(320, 568),
  '360x800': Size(360, 800),
  '412x915': Size(412, 915),
  '800x1280': Size(800, 1280),
  '568x320 horizontal': Size(568, 320),
  '915x412 horizontal': Size(915, 412),
};

const _escalas = <double>[1.0, 1.3, 2.0];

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

/// En `flutter test` todo el texto sale en Ahem (cada letra mide 1 em), casi el doble de ancho que
/// una fuente real: los desbordes salen inflados. Se carga Roboto del SDK (Inter, la fuente de la
/// app, es un poco más ancha) para que las medidas se acerquen a las del teléfono.
///
/// Si no se puede cargar, la matriz falla: medir con Ahem daría desbordes que no existen en el teléfono
/// y ocultaría otros que sí.
Future<void> _cargarRoboto() async {
  const mensaje = 'no se pudo cargar Roboto; la matriz no se mide con Ahem';
  final raiz = Platform.environment['FLUTTER_ROOT'];
  if (raiz == null || raiz.isEmpty) {
    printOnFailure('Causa: la variable de entorno FLUTTER_ROOT no está definida.');
    fail(mensaje);
  }
  final carpeta = '$raiz/bin/cache/artifacts/material_fonts';
  final cargador = FontLoader('Roboto');
  for (final archivo in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf']) {
    final f = File('$carpeta/$archivo');
    if (!f.existsSync()) {
      printOnFailure('Causa: no existe ${f.path}');
      fail(mensaje);
    }
    cargador.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await cargador.load();
}

/// El `textContrastGuideline` junta en un solo nodo todo el texto de un `SlCard` y no lo mide. Aquí se mide
/// con el mismo cálculo que la prueba de piso (`soporte/contraste.dart`): cada texto e ícono de la tarjeta
/// con su color real contra el fondo real (peor caso en degradados), piso de 3:1. Un texto sin color o sin
/// fondo determinable falla. Única exención: botón deshabilitado o cargando.
List<String> _fallosContrasteTarjetas(WidgetTester tester) {
  final fallos = <String>[];
  for (final tarjeta in find.byType(SlCard).evaluate()) {
    final enTarjeta = find.byElementPredicate((e) => e == tarjeta);
    final r = medirContraste(find.descendant(of: enTarjeta, matching: find.byType(RichText)).evaluate(), 'tarjeta');
    for (final sinFondo in r.sinFondo) {
      fallos.add(sinFondo);
    }
    for (final m in r.medidas) {
      if (m.razon < pisoContraste) {
        fallos.add("'${m.texto}' ${m.razon.toStringAsFixed(2)}:1 sobre ${hexColor(m.bg)} (mínimo $pisoContraste:1)");
      }
    }
  }
  return fallos;
}

void main() {
  setUpAll(AppTypography.useSystemFontForTests);
  setUpAll(_cargarRoboto);

  for (final caso in _casos.entries) {
    group(caso.key, () {
      for (final tam in _tamanos.entries) {
        for (final escala in _escalas) {
          testWidgets('${tam.key} x$escala', (tester) async {
            tester.view.physicalSize = tam.value;
            tester.view.devicePixelRatio = 1;
            tester.platformDispatcher.textScaleFactorTestValue = escala;
            addTearDown(tester.view.reset);
            addTearDown(tester.platformDispatcher.clearAllTestValues);
            final semantica = tester.ensureSemantics();
            final fallos = <String>[];
            // takeException solo guarda la primera línea del error; el detalle completo (widget que
            // desborda, ubicación en el código y restricciones) está en FlutterErrorDetails.
            final detalles = <FlutterErrorDetails>[];
            final manejadorPrevio = FlutterError.onError;
            FlutterError.onError = (d) {
              detalles.add(d);
              manejadorPrevio?.call(d);
            };
            try {
              await caso.value(tester);

              final excepcion = tester.takeException();
              if (excepcion != null) {
                fallos.add('excepción: ${detalles.isEmpty ? excepcion : detalles.map((d) => d.toString()).join('\n---\n')}');
              }

              for (final (nombre, guia) in [
                ('androidTapTargetGuideline', androidTapTargetGuideline),
                ('labeledTapTargetGuideline', labeledTapTargetGuideline),
              ]) {
                final r = await guia.evaluate(tester);
                if (!r.passed) fallos.add('$nombre: ${r.reason}');
              }
              for (final f in _fallosContrasteTarjetas(tester)) {
                fallos.add('contrasteTarjeta: $f');
              }
            } finally {
              FlutterError.onError = manejadorPrevio;
              semantica.dispose();
            }
            expect(fallos, isEmpty, reason: fallos.join('\n'));
          });
        }
      }
    });
  }

  testWidgets('el cálculo de contraste de tarjetas falla con un texto bajo 3:1', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _enLista(() => [const SlCard(child: Text('gris tenue', style: TextStyle(color: Color(0xFF475569))))])(tester);
    expect(_fallosContrasteTarjetas(tester), hasLength(1));
  });
}
