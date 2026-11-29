// G-02 (LOGIC-02 · C-L02-9): alarma sobre el bloqueo, orden de R1 y salidas de R3.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/pantalla_bloqueo.dart';
import 'package:safelink/presentacion/comun/rutas/apertura_pendiente.dart';
import 'package:safelink/presentacion/guardia/alarma_bloqueo.dart';

void main() {
  Future<(AlarmaBloqueo, PantallaBloqueoSimulada, AperturaPendiente)> armar(
    WidgetTester tester, {
    bool bloqueada = true,
    bool desbloquea = true,
  }) async {
    final pantalla = PantallaBloqueoSimulada(
      bloqueada: bloqueada,
      resultadoDesbloquear: desbloquea,
    );
    final apertura = AperturaPendiente();
    final alarma = AlarmaBloqueo(bloqueo: pantalla, apertura: apertura);
    addTearDown(alarma.dispose);
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    return (alarma, pantalla, apertura);
  }

  testWidgets('activar pinta primero y después pide mostrarse sobre el bloqueo (R1)', (tester) async {
    final (alarma, pantalla, _) = await armar(tester);

    alarma.activar('alt-1');

    expect(alarma.activa, isTrue);
    expect(pantalla.llamadas, isNot(contains('mostrarSobreBloqueo')), reason: 'nunca antes del frame');

    await tester.pump();
    await tester.pump();

    expect(pantalla.llamadas.where((l) => l == 'mostrarSobreBloqueo'), hasLength(1));
  });

  testWidgets('un segundo id no vuelve a pedir mostrarse sobre el bloqueo', (tester) async {
    final (alarma, pantalla, _) = await armar(tester);
    alarma.activar('alt-1');
    await tester.pump();
    await tester.pump();

    alarma.activar('alt-2');
    await tester.pump();
    await tester.pump();

    expect(alarma.alertaId, 'alt-2');
    expect(pantalla.llamadas.where((l) => l == 'mostrarSobreBloqueo'), hasLength(1));
  });

  testWidgets('dos activaciones en el mismo frame piden mostrarse una sola vez', (tester) async {
    final (alarma, pantalla, _) = await armar(tester);

    alarma.activar('alt-1');
    alarma.activar('alt-2');

    expect(alarma.alertaId, 'alt-2');
    expect(pantalla.llamadas, isNot(contains('mostrarSobreBloqueo')), reason: 'nunca antes del frame');

    await tester.pump();
    await tester.pump();

    expect(pantalla.llamadas.where((l) => l == 'mostrarSobreBloqueo'), hasLength(1));
    expect(alarma.alertaId, 'alt-2');
  });

  testWidgets('18a: verAlerta desbloquea, guarda la apertura y suelta el bloqueo', (tester) async {
    final (alarma, pantalla, apertura) = await armar(tester);
    alarma.activar('alt-1');

    await alarma.verAlerta();

    expect(pantalla.llamadas, contains('desbloquear'));
    expect(apertura.alertaId, 'alt-1');
    expect(alarma.activa, isFalse);
    expect(pantalla.llamadas, contains('soltarSobreBloqueo'));
  });

  testWidgets('18a: si desbloquear falla, la vista sigue y no hay apertura', (tester) async {
    final (alarma, _, apertura) = await armar(tester, desbloquea: false);
    alarma.activar('alt-1');

    await alarma.verAlerta();

    expect(alarma.activa, isTrue);
    expect(apertura.alertaId, isNull);
  });

  testWidgets('18b: revisarAlVolver con la pantalla ya desbloqueada abre el detalle', (tester) async {
    final (alarma, pantalla, apertura) = await armar(tester, bloqueada: false);
    alarma.activar('alt-1');

    await alarma.revisarAlVolver();

    expect(apertura.alertaId, 'alt-1');
    expect(alarma.activa, isFalse);
    expect(pantalla.llamadas, contains('soltarSobreBloqueo'));
  });

  testWidgets('revisarAlVolver con la pantalla bloqueada no cambia nada', (tester) async {
    final (alarma, _, apertura) = await armar(tester, bloqueada: true);
    alarma.activar('alt-1');

    await alarma.revisarAlVolver();

    expect(alarma.activa, isTrue);
    expect(apertura.alertaId, isNull);
  });

  testWidgets('desactivar suelta el bloqueo antes de apagar la vista (R3)', (tester) async {
    final (alarma, pantalla, _) = await armar(tester);
    alarma.activar('alt-1');
    await tester.pump();

    final salida = alarma.desactivar();

    expect(pantalla.llamadas.last, 'soltarSobreBloqueo');
    expect(alarma.activa, isTrue, reason: 'la vista se apaga después de soltar');

    await salida;

    expect(alarma.activa, isFalse);
  });

  testWidgets('desactivar con la alarma inactiva también suelta, sin error', (tester) async {
    final (alarma, pantalla, _) = await armar(tester);

    await alarma.desactivar();

    expect(pantalla.llamadas, contains('soltarSobreBloqueo'));
    expect(alarma.activa, isFalse);
  });

  testWidgets('18e: dispose suelta el bloqueo antes de dejar de estar activa', (tester) async {
    final pantalla = PantallaBloqueoSimulada();
    final apertura = AperturaPendiente();
    final alarma = AlarmaBloqueo(bloqueo: pantalla, apertura: apertura);
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    alarma.activar('alt-1');

    alarma.dispose();

    expect(pantalla.llamadas, contains('soltarSobreBloqueo'));
    expect(alarma.activa, isFalse);
  });
}
