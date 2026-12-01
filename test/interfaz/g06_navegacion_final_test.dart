// Pruebas de interfaz de UI-01 para NavegacionPage: cierre de seguimiento en
// cerrada, vistas finales para sinRespuesta y resueltaPorAdmin, y distancia nula
// sin "0 m" ni infinito. Modo simulado con ViewModel real sobre repositorio en memoria.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/memoria_alerta_guardia_repository.dart';
import 'package:safelink/datos/memoria_base_datos.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/comun/tema/theme.dart';
import 'package:safelink/presentacion/guardia/navegacion_page.dart';
import 'package:safelink/presentacion/guardia/navegacion_view_model.dart';
import 'package:safelink/presentacion/guardia/widgets/widgets_guardia.dart';

/// Repositorio en memoria cuyo stream de alerta permite empujar transiciones
/// exactas desde la prueba, conservando el perfil y las reglas reales.
class _RepoNavegacionControlado extends MemoriaAlertaGuardiaRepository {
  _RepoNavegacionControlado(super.db, this._flujo);

  final Stream<Alerta> _flujo;

  @override
  Stream<Alerta> escucharAlerta(String alertaId) => _flujo;
}

Alerta _alerta({
  EstadoAlerta estado = EstadoAlerta.enAtencion,
  PuntoGeo? ubicacion = const PuntoGeo(18.8505, -99.2007),
}) =>
    Alerta(
      id: 'alt-nav-1',
      usuarioId: 'usr-1',
      nombreUsuario: 'Rosa María Díaz',
      telefonoUsuario: '7771234567',
      guardiaId: 'grd-1',
      estado: estado,
      metodo: MetodoDisparo.toque,
      disparadaEn: DateTime(2026, 11, 28, 10, 30),
      ubicacion: ubicacion,
      rumbo: 40,
    );

Future<void> _bombear(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(AppTypography.useSystemFontForTests);

  Future<({MemoriaBaseDatos db, StreamController<Alerta> flujo})> montarNavegacion(
    WidgetTester tester, {
    required Alerta inicial,
  }) async {
    final db = MemoriaBaseDatos(latencia: Duration.zero);
    addTearDown(db.dispose);
    db.usuarioActualId = 'grd-1';

    final flujo = StreamController<Alerta>.broadcast();
    addTearDown(flujo.close);

    final repo = _RepoNavegacionControlado(db, flujo.stream);
    final vm = NavegacionViewModel(repo, inicial.id, config: Configuracion.porDefecto);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: NavegacionPage(viewModel: vm),
      ),
    );
    await _bombear(tester);

    flujo.add(inicial);
    await _bombear(tester);
    return (db: db, flujo: flujo);
  }

  testWidgets('UI-01 (criterio 8): al pasar a cerrada muestra AlertaAtendidaView y no redibuja el mapa',
      (tester) async {
    final ctx = await montarNavegacion(tester, inicial: _alerta());

    expect(find.byType(MapaRutaGuardia), findsOneWidget);

    ctx.flujo.add(_alerta(estado: EstadoAlerta.cerrada));
    await _bombear(tester);

    expect(find.byType(AlertaAtendidaView), findsOneWidget);
    expect(find.byType(MapaRutaGuardia), findsNothing);

    // Una emisión posterior en el stream no vuelve a dibujar el mapa porque el
    // ViewModel ya canceló la suscripción al entrar a un estado terminal.
    ctx.flujo.add(_alerta(estado: EstadoAlerta.enAtencion, ubicacion: const PuntoGeo(18.855, -99.205)));
    await _bombear(tester);

    expect(find.byType(AlertaAtendidaView), findsOneWidget);
    expect(find.byType(MapaRutaGuardia), findsNothing);
  });

  testWidgets('UI-01 (criterio 10): con sinRespuesta muestra AlertaTerminadaView sin mapa', (tester) async {
    await montarNavegacion(tester, inicial: _alerta(estado: EstadoAlerta.sinRespuesta));

    expect(find.byType(AlertaTerminadaView), findsOneWidget);
    expect(find.text('Sin respuesta'), findsOneWidget);
    expect(find.text('Esta alerta terminó. Ya no necesitas ir al lugar.'), findsOneWidget);
    expect(find.text('Volver al listado'), findsOneWidget);
    expect(find.byType(MapaRutaGuardia), findsNothing);
  });

  testWidgets('UI-01 (criterio 10): con resueltaPorAdmin muestra AlertaTerminadaView sin mapa', (tester) async {
    await montarNavegacion(tester, inicial: _alerta(estado: EstadoAlerta.resueltaPorAdmin));

    expect(find.byType(AlertaTerminadaView), findsOneWidget);
    expect(find.text('Resuelta por administrador'), findsOneWidget);
    expect(find.text('Esta alerta terminó. Ya no necesitas ir al lugar.'), findsOneWidget);
    expect(find.text('Volver al listado'), findsOneWidget);
    expect(find.byType(MapaRutaGuardia), findsNothing);
  });

  testWidgets('UI-01 (criterio 11): con distancia nula muestra "Calculando ubicación…" y botón "Llegué" sin infinito',
      (tester) async {
    await montarNavegacion(
      tester,
      inicial: _alerta(estado: EstadoAlerta.enAtencion, ubicacion: null),
    );

    expect(find.text('Calculando ubicación…'), findsOneWidget);
    expect(find.textContaining('llegada en'), findsNothing);
    expect(find.text('0 m'), findsNothing);

    expect(find.text('Llegué'), findsOneWidget);
    expect(find.textContaining('∞'), findsNothing);
    expect(find.textContaining('Infinity'), findsNothing);
  });
}
