// Pruebas de interfaz de UI-01: MapaSafeLink en modo teselas y modo simulado,
// cono de rumbo, ruta (línea recta vs calles), ubicación faltante, alturas y
// seguimiento de cámara con botón "Centrar".
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/comun/tema/theme.dart';
import 'package:safelink/presentacion/comun/widgets/widgets.dart';
import 'package:safelink/presentacion/guardia/widgets/widgets_guardia.dart';

const _configTeselas = ConfigMapa(
  proveedor: ProveedorMapa.teselas,
  urlTeselas: 'https://teselas.invalid/{z}/{x}/{y}.png',
);

const _usuario = PuntoGeo(18.8505, -99.2007);
const _guardia = PuntoGeo(18.8460, -99.2050);

Widget _envolver(Widget child, {ConfigMapa? config}) {
  final app = MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(body: Center(child: child)),
  );
  return config == null ? app : AmbienteMapa(config: config, child: app);
}

EscenaMapa _escena({
  PuntoGeo? usuario = _usuario,
  PuntoGeo? guardia = _guardia,
  int? rumbo,
  RutaCalculada? ruta,
  int? radio = 50,
  bool faltaUsuario = false,
}) =>
    EscenaMapa(
      puntos: [
        if (usuario != null) PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: rumbo),
        if (guardia != null) PuntoMapa(posicion: guardia, tipo: TipoPuntoMapa.guardia),
      ],
      ruta: ruta,
      radioGeocercaMetros: radio,
      faltaUbicacionUsuario: faltaUsuario,
      faltaUbicacionGuardia: guardia == null,
    );

void main() {
  setUpAll(AppTypography.useSystemFontForTests);

  testWidgets('UI-01: en modo simulado (sin AmbienteMapa) dibuja MapPlaceholder', (tester) async {
    await tester.pumpWidget(
      _envolver(MapaSafeLink(escena: _escena(rumbo: 40), alto: 200)),
    );
    await tester.pump();

    expect(find.byType(MapPlaceholder), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.text('Centrar'), findsNothing);
  });

  testWidgets('UI-01: en modo teselas construye FlutterMap con TileLayer, atribución y marcadores', (tester) async {
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: _escena(rumbo: 90), alto: 200),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(MapPlaceholder), findsNothing);

    final capaTeselas = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(capaTeselas.tileProvider.headers['User-Agent'], contains('com.utez.safelink'));

    expect(find.byType(RichAttributionWidget), findsOneWidget);
    expect(find.text(ConfigMapa.atribucionPorDefecto), findsWidgets);

    final marcadores = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(marcadores.markers, hasLength(2));
  });

  testWidgets('UI-01: con rumbo dibuja el cono rotado; sin rumbo no existe', (tester) async {
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: _escena(rumbo: 90), alto: 200),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    expect(find.byType(ConoRumboMapa), findsOneWidget);
    final transform = tester.widget<Transform>(
      find.descendant(of: find.byType(ConoRumboMapa), matching: find.byType(Transform)),
    );
    // Rotación de 90° en Z: sin(90°) ≈ 1, cos(90°) ≈ 0.
    expect(transform.transform.entry(0, 0), closeTo(math.cos(math.pi / 2), 1e-4));
    expect(transform.transform.entry(1, 0), closeTo(math.sin(math.pi / 2), 1e-4));

    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: _escena(rumbo: null), alto: 200),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    expect(find.byType(ConoRumboMapa), findsNothing);
  });

  testWidgets('UI-01: ruta lineaRecta es discontinua con texto "Línea recta"; calles es continua sin texto',
      (tester) async {
    final lineaRecta = RutaCalculada.lineaRecta(_guardia, _usuario);
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: _escena(ruta: lineaRecta), alto: 300),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    expect(find.text('Línea recta'), findsOneWidget);
    final capaRecta = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(capaRecta.polylines.single.pattern, isNot(const StrokePattern.solid()));

    final porCalles = RutaCalculada(
      puntos: const [_guardia, PuntoGeo(18.8480, -99.2030), _usuario],
      fuente: FuenteRuta.calles,
    );
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: _escena(ruta: porCalles), alto: 300),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    expect(find.text('Línea recta'), findsNothing);
    final capaCalles = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(capaCalles.polylines.single.pattern, const StrokePattern.solid());
  });

  testWidgets('UI-01: con faltaUbicacionUsuario muestra "Ubicación no disponible" y no dibuja mapa', (tester) async {
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(
          escena: _escena(usuario: null, faltaUsuario: true),
          alto: 200,
        ),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    expect(find.text('Ubicación no disponible'), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.byType(MapPlaceholder), findsNothing);
  });

  testWidgets('UI-01: alto es 200 en detalle y 300 en navegación', (tester) async {
    await tester.pumpWidget(
      _envolver(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MapaDetalleAlerta(escena: _escena()),
            MapaRutaGuardia(escena: _escena(), distancia: 500),
          ],
        ),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    expect(tester.getSize(find.byType(MapaDetalleAlerta)).height, 200.0);
    expect(tester.getSize(find.byType(MapaRutaGuardia)).height, 300.0);
  });

  testWidgets('UI-01: la cámara sigue los puntos, se pausa al arrastrar y "Centrar" retoma el seguimiento',
      (tester) async {
    final controlador = MapController();
    addTearDown(controlador.dispose);

    final escena1 = _escena(
      usuario: const PuntoGeo(18.8505, -99.2007),
      guardia: const PuntoGeo(18.8460, -99.2050),
    );
    final escena2 = _escena(
      usuario: const PuntoGeo(18.8620, -99.1880),
      guardia: const PuntoGeo(18.8580, -99.1920),
    );
    final escena3 = _escena(
      usuario: const PuntoGeo(18.8750, -99.1750),
      guardia: const PuntoGeo(18.8700, -99.1800),
    );
    final escena4 = _escena(
      usuario: const PuntoGeo(18.8900, -99.1600),
      guardia: const PuntoGeo(18.8850, -99.1650),
    );

    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: escena1, alto: 300, controlador: controlador),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    final centroInicial = controlador.camera.center;
    expect(find.text('Centrar'), findsNothing);

    // (a) Escena nueva sin gestos: el centro cambia al nuevo encuadre y no aparece "Centrar".
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: escena2, alto: 300, controlador: controlador),
        config: _configTeselas,
      ),
    );
    await tester.pump();
    await tester.pump();

    final centroTrasEscena2 = controlador.camera.center;
    expect(centroTrasEscena2, isNot(equals(centroInicial)));
    expect(find.text('Centrar'), findsNothing);

    // (b) Arrastrar el mapa hace aparecer "Centrar" y una escena nueva NO mueve la cámara.
    await tester.drag(find.byType(FlutterMap), const Offset(120, 80));
    await tester.pump();

    expect(find.text('Centrar'), findsOneWidget);
    final centroTrasArrastre = controlador.camera.center;

    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: escena3, alto: 300, controlador: controlador),
        config: _configTeselas,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(controlador.camera.center, equals(centroTrasArrastre));
    expect(find.text('Centrar'), findsOneWidget);

    // (c) Tocar "Centrar" vuelve al encuadre de la escena actual y el botón desaparece.
    await tester.tap(find.text('Centrar'));
    await tester.pump();

    final centroRecentrado = controlador.camera.center;
    expect(centroRecentrado, isNot(equals(centroTrasArrastre)));
    expect(find.text('Centrar'), findsNothing);

    // Una escena posterior vuelve a mover la cámara automáticamente.
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: escena4, alto: 300, controlador: controlador),
        config: _configTeselas,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(controlador.camera.center, isNot(equals(centroRecentrado)));
    expect(find.text('Centrar'), findsNothing);
  });

  testWidgets('L2: sin error de teselas no aparece el banner', (tester) async {
    await tester.pumpWidget(
      _envolver(MapaSafeLink(escena: _escena(), alto: 200)),
    );
    await tester.pump();

    expect(find.text(_textoTeselas), findsNothing);
  });

  testWidgets('L2: al fallar una tesela aparece el banner', (tester) async {
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: _escena(), alto: 200),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    await _dispararErrorDeTesela(tester);

    expect(find.text(_textoTeselas), findsOneWidget);
    expect(find.byType(SlBanner), findsOneWidget);
  });

  testWidgets('L2: un segundo error de teselas no duplica el banner ni lanza', (tester) async {
    await tester.pumpWidget(
      _envolver(
        MapaSafeLink(escena: _escena(), alto: 200),
        config: _configTeselas,
      ),
    );
    await tester.pump();

    await _dispararErrorDeTesela(tester);
    expect(find.text(_textoTeselas), findsOneWidget);

    await _dispararErrorDeTesela(tester);

    expect(find.text(_textoTeselas), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Texto exacto que muestra el mapa cuando sus teselas no cargan.
const _textoTeselas = 'No se pudieron cargar las teselas del mapa';

/// Invoca el `errorTileCallback` del TileLayer como lo haría flutter_map.
Future<void> _dispararErrorDeTesela(WidgetTester tester) async {
  final capa = tester.widget<TileLayer>(find.byType(TileLayer));
  final tesela = TileImage(
    vsync: const TestVSync(),
    coordinates: const TileCoordinates(0, 0, 0),
    imageProvider: const NetworkImage('https://teselas.invalid/0/0/0.png'),
    onLoadComplete: (_) {},
    onLoadError: (_, __, ___) {},
    tileDisplay: const TileDisplay.instantaneous(),
    errorImage: null,
    cancelLoading: Completer<void>(),
  );
  capa.errorTileCallback!(tesela, Exception('sin red'), StackTrace.empty);
  await tester.pump();
}
