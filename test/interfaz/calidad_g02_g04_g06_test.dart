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
Future<void> _cargarRoboto() async {
  final raiz = Platform.environment['FLUTTER_ROOT'];
  if (raiz == null) return;
  final carpeta = '$raiz/bin/cache/artifacts/material_fonts';
  final cargador = FontLoader('Roboto');
  for (final archivo in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf']) {
    final f = File('$carpeta/$archivo');
    if (f.existsSync()) cargador.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await cargador.load();
}

const _piso = 3.0;

/// Pintores internos de Flutter que solo dibujan bordes, divisores o indicadores y no cambian el fondo.
const _pintoresDeBorde = {'_ShapeBorderPainter', '_DividerPainter', '_IndicatorPainter'};

/// Fondos posibles detrás de un elemento: uno solo, o uno por cada color de un degradado.
typedef _Fondo =({List<Color> colores, bool indeterminado});

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Contraste WCAG entre dos colores opacos.
double _contraste(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  final claro = x > y ? x : y, oscuro = x > y ? y : x;
  return (claro + 0.05) / (oscuro + 0.05);
}

/// Fondo real detrás de [el]: se sube por los ancestros reuniendo las capas de color hasta la primera
/// opaca y se mezclan de abajo hacia arriba. Un degradado aporta un fondo por cada uno de sus colores
/// (luego se conserva el peor caso). Un `CustomPaint` con painter, o una decoración con imagen, antes de
/// esa capa dejan el fondo sin determinar. Devuelve también la opacidad acumulada que se le aplica al texto.
({_Fondo fondo, double opacidad}) _fondoDe(Element el) {
  final capas = <List<Color>>[];
  var opacidad = 1.0;
  var indeterminado = false;
  var opaco = false;
  el.visitAncestorElements((a) {
    final w = a.widget;
    List<Color> capa = const [];
    if (w is Opacity) {
      opacidad *= w.opacity;
    } else if (w is FadeTransition) {
      opacidad *= w.opacity.value;
    } else if (w is AnimatedOpacity) {
      opacidad *= w.opacity;
    } else if (w is Material) {
      final tema = Theme.of(a);
      final c = w.color ??
          switch (w.type) {
            MaterialType.canvas => tema.canvasColor,
            MaterialType.card => tema.cardColor,
            _ => null,
          };
      if (c != null) capa = [c];
    } else if (w is DecoratedBox) {
      final d = w.decoration;
      if (w.position == DecorationPosition.background) {
        final ({Color? color, Gradient? degradado, bool imagen}) p = switch (d) {
          BoxDecoration() => (color: d.color, degradado: d.gradient, imagen: d.image != null),
          ShapeDecoration() => (color: d.color, degradado: d.gradient, imagen: d.image != null),
          _ => (color: null, degradado: null, imagen: true),
        };
        if (p.imagen) indeterminado = true;
        // El degradado se pinta encima del color de la misma decoración.
        if (p.degradado != null) {
          capa = p.degradado!.colors;
        } else if (p.color != null) {
          capa = [p.color!];
        }
      }
    } else if (w is ColoredBox) {
      capa = [w.color];
    } else if (w is Scaffold) {
      capa = [w.backgroundColor ?? Theme.of(a).scaffoldBackgroundColor];
    } else if (w is CustomPaint && w.painter != null && !_pintoresDeBorde.contains(w.painter.runtimeType.toString())) {
      indeterminado = true;
    }
    if (capa.isNotEmpty && capa.every((c) => c.a > 0)) {
      capas.add(capa);
      if (capa.every((c) => c.a >= 1)) opaco = true;
    }
    return !opaco;
  });
  var fondos = <Color>[AppColors.background];
  for (final capa in capas.reversed) {
    fondos = [for (final base in fondos) for (final c in capa) Color.alphaBlend(c, base)];
  }
  return (fondo: (colores: fondos, indeterminado: indeterminado), opacidad: opacidad);
}

/// Único caso exento del piso: el texto y el ícono de un botón deshabilitado o cargando (un `SlButton`
/// cargando también llega sin callback). Motivo: 'componente inactivo, exento de contraste'.
bool _enBotonInactivo(Element el) {
  var inactivo = false;
  el.visitAncestorElements((a) {
    final w = a.widget;
    if (w is ButtonStyleButton) {
      inactivo = !w.enabled;
      return false;
    }
    return true;
  });
  return inactivo;
}

/// El `textContrastGuideline` junta en un solo nodo todo el texto de un `SlCard` y no lo mide. Aquí se mide
/// con el mismo criterio que la prueba de piso (`contraste_piso_3_1_test.dart`): cada texto e ícono de la
/// tarjeta con su color real contra el fondo real (peor caso en degradados), piso de 3:1. Un texto sin
/// color o sin fondo determinable falla. Única exención: botón deshabilitado o cargando.
List<String> _fallosContrasteTarjetas(WidgetTester tester) {
  final fallos = <String>[];
  for (final tarjeta in find.byType(SlCard).evaluate()) {
    final enTarjeta = find.byElementPredicate((e) => e == tarjeta);
    for (final el in find.descendant(of: enTarjeta, matching: find.byType(RichText)).evaluate()) {
      final caja = el.renderObject;
      if (caja is! RenderBox || !caja.hasSize || caja.size.isEmpty) continue;
      final hojas = <(String, TextStyle?)>[];
      void visitar(InlineSpan s, TextStyle? heredado) {
        if (s is! TextSpan) return;
        final estilo = heredado == null ? s.style : heredado.merge(s.style);
        final t = s.text;
        if (t != null && t.trim().isNotEmpty) hojas.add((t, estilo));
        for (final h in s.children ?? const <InlineSpan>[]) {
          visitar(h, estilo);
        }
      }

      visitar((el.widget as RichText).text, null);
      if (hojas.isEmpty) continue;
      final f = _fondoDe(el);
      if (f.opacidad <= 0 || _enBotonInactivo(el)) continue;
      for (final (texto, estilo) in hojas) {
        final color = estilo?.color;
        if (color == null || f.fondo.indeterminado) {
          fallos.add("'${texto.trim()}' ${color == null ? 'sin color de texto' : 'fondo indeterminado'}");
          continue;
        }
        var peor = double.infinity;
        var fondoPeor = f.fondo.colores.first;
        for (final fondo in f.fondo.colores) {
          final r = _contraste(Color.alphaBlend(color.withValues(alpha: color.a * f.opacidad), fondo), fondo);
          if (r < peor) {
            peor = r;
            fondoPeor = fondo;
          }
        }
        if (peor < _piso) {
          fallos.add("'${texto.trim()}' ${peor.toStringAsFixed(2)}:1 sobre ${_hex(fondoPeor)} (mínimo $_piso:1)");
        }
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
            try {
              await caso.value(tester);

              final excepcion = tester.takeException();
              if (excepcion != null) fallos.add('excepción: $excepcion');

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
