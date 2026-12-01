// Pruebas de interfaz de G-04: la foto se amplía a pantalla completa y el
// detalle indica qué dato falta. Widgets puros, sin la app completa.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/comun/tema/theme.dart';
import 'package:safelink/presentacion/guardia/widgets/widgets_guardia.dart';

const _url = 'https://ejemplo.mx/foto.jpg';
const _etiqueta = 'Fotografía del entorno de la alerta';

Widget envolver(Widget child) => MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(body: SingleChildScrollView(padding: AppSpacing.screen, child: child)),
    );

/// Deja la imagen en la caché de Flutter para que `Image.network` no salga a la
/// red. Decodificar una imagen es trabajo real: va con `runAsync`.
Future<void> fotoEnCache(WidgetTester tester, String url) async {
  await tester.runAsync(() async {
    final imagen = await createTestImage(width: 4, height: 3);
    imageCache.putIfAbsent(
      NetworkImage(url),
      () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: imagen))),
    );
  });
}

/// Rutas, Hero y visor animan: pumps fijos en vez de `pumpAndSettle`.
Future<void> bombear(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Alerta alerta({PuntoGeo? ubicacion, int? rumbo}) => Alerta(
      id: 'alt-x',
      usuarioId: 'usr-1',
      nombreUsuario: 'Rosa María Díaz',
      estado: EstadoAlerta.pendienteUbicacion,
      metodo: MetodoDisparo.toque,
      disparadaEn: DateTime(2026, 11, 28, 10, 30),
      ubicacion: ubicacion,
      rumbo: rumbo,
    );

void main() {
  setUpAll(AppTypography.useSystemFontForTests);

  // Cada prueba parte de una caché de imágenes vacía: si no, la foto de una
  // prueba "cargaría" en la siguiente sin pasar por la red.
  setUp(() {
    imageCache.clear();
    imageCache.clearLiveImages();
  });

  // ── G-04, criterio 3: la foto se amplía ──────────────────────────────────

  testWidgets('G-04: la foto se amplía a pantalla completa y se cierra', (tester) async {
    await fotoEnCache(tester, _url);
    final semantica = tester.ensureSemantics();

    await tester.pumpWidget(envolver(const FotoEvidencia(url: _url, heroTag: 'foto-alt-1')));
    await bombear(tester);

    expect(find.bySemanticsLabel('Ampliar fotografía'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Ampliar fotografía'));
    await bombear(tester);

    expect(find.byType(VisorFoto), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget, reason: 'el visor permite zoom');
    expect(find.byTooltip('Cerrar'), findsOneWidget);
    expect(find.bySemanticsLabel(_etiqueta), findsOneWidget, reason: 'lector de pantalla');

    // D23: el visor solo muestra la foto.
    expect(find.text('Compartir'), findsNothing);
    expect(find.text('Guardar'), findsNothing);

    await tester.tap(find.byTooltip('Cerrar'));
    await bombear(tester);

    expect(find.byType(VisorFoto), findsNothing);
    expect(find.byType(FotoEvidencia), findsOneWidget, reason: 'vuelve al detalle');
    semantica.dispose();
  });

  testWidgets('G-04: el doble toque acerca la foto y la vuelve a alejar', (tester) async {
    await fotoEnCache(tester, _url);
    await tester.pumpWidget(envolver(const FotoEvidencia(url: _url, heroTag: 'foto-alt-1')));
    await bombear(tester);

    await tester.tap(find.byType(InkWell));
    await bombear(tester);

    final visor = find.byType(InteractiveViewer);
    expect(visor, findsOneWidget);
    double escala() =>
        tester.widget<InteractiveViewer>(visor).transformationController!.value.getMaxScaleOnAxis();
    expect(escala(), 1.0);

    final centro = tester.getCenter(visor);
    await tester.tapAt(centro);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(centro);
    await tester.pump();
    expect(escala(), 2.0, reason: 'el doble toque acerca');

    await tester.tapAt(centro);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(centro);
    await tester.pump();
    expect(escala(), 1.0, reason: 'otro doble toque vuelve a la foto completa');

    // Deja vencer el temporizador del reconocedor de doble toque.
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('G-04: el doble toque amplía centrado en el punto tocado', (tester) async {
    await fotoEnCache(tester, _url);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark(), home: const VisorFoto(url: _url, etiqueta: _etiqueta)),
    );
    await bombear(tester);

    final visor = find.byType(InteractiveViewer);
    final controlador = tester.widget<InteractiveViewer>(visor).transformationController!;
    final origen = tester.getTopLeft(visor);
    const puntoLocal = Offset(220, 140);
    final puntoGlobal = origen + puntoLocal;

    await tester.tapAt(puntoGlobal);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(puntoGlobal);
    await tester.pump();

    final matriz = controlador.value;
    final traslacion = matriz.getTranslation();
    expect(matriz.getMaxScaleOnAxis(), 2.0, reason: 'el doble toque acerca a 2x');
    expect(traslacion.x, closeTo(-puntoLocal.dx, 0.5), reason: 'el punto tocado queda fijo en X');
    expect(traslacion.y, closeTo(-puntoLocal.dy, 0.5), reason: 'el punto tocado queda fijo en Y');

    await tester.tapAt(puntoGlobal);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(puntoGlobal);
    await tester.pump();

    expect(controlador.value.getMaxScaleOnAxis(), 1.0);
    expect(controlador.value.getTranslation().x, 0.0);
    expect(controlador.value.getTranslation().y, 0.0);

    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('G-04: el zoom se reinicia al cerrar el visor', (tester) async {
    await fotoEnCache(tester, _url);
    await tester.pumpWidget(envolver(const FotoEvidencia(url: _url, heroTag: 'foto-alt-1')));
    await bombear(tester);

    await tester.tap(find.byType(InkWell));
    await bombear(tester);

    final visor = find.byType(InteractiveViewer);
    final controlador = tester.widget<InteractiveViewer>(visor).transformationController!;
    final centro = tester.getCenter(visor);

    await tester.tapAt(centro);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(centro);
    await tester.pump();
    expect(controlador.value.getMaxScaleOnAxis(), 2.0);
    await tester.pump(const Duration(milliseconds: 400));

    // Al tocar Cerrar, la matriz regresa a 1x antes de completar la salida.
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pump();
    expect(controlador.value, Matrix4.identity(), reason: 'el zoom se reinicia al cerrar');
    await bombear(tester);
    expect(find.byType(VisorFoto), findsNothing);

    // Al volver a abrir el visor, inicia en 1x.
    await tester.tap(find.byType(InkWell));
    await bombear(tester);
    final nuevoControlador = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!;
    expect(nuevoControlador.value.getMaxScaleOnAxis(), 1.0);
  });

  testWidgets('G-04: el botón Cerrar tiene área táctil mínima de 48 dp y fondo circular', (tester) async {
    await fotoEnCache(tester, _url);
    for (final tema in [AppTheme.dark(), ThemeData.light(useMaterial3: true)]) {
      await tester.pumpWidget(
        MaterialApp(theme: tema, home: const VisorFoto(url: _url, etiqueta: _etiqueta)),
      );
      await bombear(tester);

      final botonFinder = find.ancestor(of: find.byIcon(Icons.close_rounded), matching: find.byType(IconButton));
      expect(botonFinder, findsOneWidget);

      final tamano = tester.getSize(botonFinder);
      expect(tamano.width, greaterThanOrEqualTo(48.0), reason: 'ancho mínimo de 48 dp');
      expect(tamano.height, greaterThanOrEqualTo(48.0), reason: 'alto mínimo de 48 dp');

      final estilo = tester.widget<IconButton>(botonFinder).style!;
      final fondo = estilo.backgroundColor?.resolve(const <WidgetState>{});
      final forma = estilo.shape?.resolve(const <WidgetState>{});
      expect(fondo, isNotNull, reason: 'fondo semitransparente visible sobre cualquier foto');
      expect(fondo!.a, lessThan(1.0), reason: 'fondo semitransparente');
      expect(forma, isA<CircleBorder>(), reason: 'fondo circular');
    }
  });

  testWidgets('G-04: la miniatura es un solo nodo "Ampliar fotografía"', (tester) async {
    await fotoEnCache(tester, _url);
    final semantica = tester.ensureSemantics();

    await tester.pumpWidget(envolver(const FotoEvidencia(url: _url, heroTag: 'foto-alt-1')));
    await bombear(tester);

    expect(find.bySemanticsLabel('Ampliar fotografía').evaluate().length, 1, reason: 'un solo nodo para el lector');
    semantica.dispose();
  });

  testWidgets('G-04: la capa del toque va encima de la foto en la miniatura', (tester) async {
    await fotoEnCache(tester, _url);
    await tester.pumpWidget(envolver(const FotoEvidencia(url: _url)));
    await bombear(tester);

    final stack = tester.widget<Stack>(
      find.descendant(of: find.byType(FotoEvidencia), matching: find.byType(Stack)).first,
    );
    final hijos = stack.children;
    // La foto es el único hijo que no va posicionado: fija el tamaño del Stack.
    final indiceFoto = hijos.indexWhere((w) => w is! Positioned);
    final indiceToque = hijos.length - 1;

    expect(indiceFoto, isNonNegative, reason: 'la foto va de fondo');
    expect(hijos[indiceToque], isA<Positioned>(), reason: 'la capa del toque va al final del Stack');
    expect(indiceToque, greaterThan(indiceFoto), reason: 'el toque va encima de la foto');

    final capa = (hijos[indiceToque] as Positioned).child as Material;
    expect(capa.type, MaterialType.transparency);
    expect(capa.child, isA<InkWell>());
  });

  testWidgets('G-04: sin foto no se puede ampliar y el aviso no cambia', (tester) async {
    await tester.pumpWidget(envolver(const FotoEvidencia(url: null)));

    expect(find.text('Fotografía no disponible'), findsOneWidget);
    expect(find.descendant(of: find.byType(FotoEvidencia), matching: find.byType(InkWell)), findsNothing);
    expect(find.byType(VisorFoto), findsNothing);
  });

  testWidgets('G-04: si la foto no carga, avisa y no se puede ampliar', (tester) async {
    await tester.pumpWidget(envolver(const FotoEvidencia(url: _url)));
    // El cliente HTTP falso de las pruebas responde fuera del reloj simulado.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await bombear(tester);

    expect(find.text('No se pudo cargar la foto'), findsOneWidget);
    expect(find.descendant(of: find.byType(FotoEvidencia), matching: find.byType(InkWell)), findsNothing);
    expect(find.byType(VisorFoto), findsNothing);
  });

  testWidgets('G-04: el visor avisa cuando la foto no carga y no anuncia imagen', (tester) async {
    final semantica = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark(), home: const VisorFoto(url: _url, etiqueta: _etiqueta)),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await bombear(tester);

    expect(find.text('No se pudo cargar la foto'), findsOneWidget);
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(find.bySemanticsLabel(_etiqueta), findsNothing, reason: 'no hay imagen que anunciar');
    expect(find.byTooltip('Cerrar'), findsOneWidget, reason: 'se puede salir del visor');
    semantica.dispose();
  });

  // ── G-04, criterio 4: se indica qué dato falta ───────────────────────────

  testWidgets('G-04: sin ubicación la tarjeta dice "Ubicación no disponible"', (tester) async {
    final a = alerta(rumbo: 40);
    await tester.pumpWidget(envolver(TarjetaDatosAlerta(alerta: a, ahora: a.disparadaEn)));

    expect(find.text('Ubicación no disponible'), findsOneWidget);
    expect(find.text('Distancia'), findsNothing);
    expect(find.text('Rumbo no disponible'), findsNothing, reason: 'el rumbo sí existe');
  });

  testWidgets('G-04: con ubicación la tarjeta muestra la distancia como hoy', (tester) async {
    final a = alerta(ubicacion: const PuntoGeo(18.92, -99.23), rumbo: 40);
    await tester.pumpWidget(envolver(TarjetaDatosAlerta(alerta: a, ahora: a.disparadaEn, distancia: 640)));

    expect(find.text('Distancia'), findsOneWidget);
    expect(find.text('640 m'), findsOneWidget);
    expect(find.text('Ubicación no disponible'), findsNothing);
  });

  testWidgets('G-04: sin rumbo sigue el aviso "Rumbo no disponible"', (tester) async {
    final a = alerta(ubicacion: const PuntoGeo(18.92, -99.23));
    await tester.pumpWidget(envolver(TarjetaDatosAlerta(alerta: a, ahora: a.disparadaEn, distancia: 640)));

    expect(find.text('Rumbo no disponible'), findsOneWidget);
    expect(find.text('Distancia'), findsOneWidget);
  });
}
