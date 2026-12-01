// G-02 (LOGIC-02 · C-L02-5): coordinador de push, apertura, bloqueo y duplicados.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/avisos_push.dart';
import 'package:safelink/datos/memoria_sesion_guardada.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/datos/pantalla_bloqueo.dart';
import 'package:safelink/dominio/aviso_alerta.dart';
import 'package:safelink/dominio/enums.dart';
import 'package:safelink/presentacion/comun/rutas/apertura_pendiente.dart';
import 'package:safelink/presentacion/comun/rutas/app_routes.dart';
import 'package:safelink/presentacion/guardia/alarma_bloqueo.dart';
import 'package:safelink/presentacion/guardia/coordinador_avisos.dart';
import 'package:safelink/presentacion/sesion/sesion_view_model.dart';

import 'espias.dart';

void main() {
  const id = '11111111-2222-3333-4444-555555555555';

  ({
    CoordinadorAvisos coordinador,
    AvisosPushSimulados push,
    NotificacionesAlertaSimuladas notificaciones,
    PantallaBloqueoSimulada pantalla,
    AlarmaBloqueo alarma,
    AperturaPendiente apertura,
    RegistroAvisosAbiertos abiertos,
    SesionViewModel sesion,
    ValueNotifier<String> ruta,
  }) armar({
    NotificacionesAlertaSimuladas? notificaciones,
    PantallaBloqueoSimulada? pantalla,
    String ruta = '/guard/profile',
    bool conGuardia = true,
  }) {
    final auth = AuthEspia(usuarioActual: conGuardia ? usuarioPrueba(rol: RolUsuario.guardia) : null);
    final sesion = SesionViewModel(auth, MemoriaSesionGuardada());
    final push = AvisosPushSimulados();
    final avisos = notificaciones ?? NotificacionesAlertaSimuladas();
    final bloqueo = pantalla ?? PantallaBloqueoSimulada(bloqueada: false);
    final apertura = AperturaPendiente();
    final abiertos = RegistroAvisosAbiertos();
    final alarma = AlarmaBloqueo(bloqueo: bloqueo, apertura: apertura);
    final rutaActual = ValueNotifier<String>(ruta);
    final coordinador = CoordinadorAvisos(
      push: push,
      notificaciones: avisos,
      apertura: apertura,
      sesion: sesion,
      abiertos: abiertos,
      bloqueo: bloqueo,
      alarma: alarma,
      rutaActual: rutaActual,
    );
    return (
      coordinador: coordinador,
      push: push,
      notificaciones: avisos,
      pantalla: bloqueo,
      alarma: alarma,
      apertura: apertura,
      abiertos: abiertos,
      sesion: sesion,
      ruta: rutaActual,
    );
  }

  Future<void> dejarListo(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
  }

  testWidgets('un toque con la app viva y sesión de guardia deja la apertura', (tester) async {
    final t = armar();
    await dejarListo(tester);
    await t.coordinador.iniciar();

    t.notificaciones.tocar(id);
    await tester.pump();

    expect(t.abiertos.fueAbierta(id), isTrue);
    expect(t.apertura.alertaId, id);
    expect(t.alarma.activa, isFalse);
  });

  testWidgets('un toque con la app viva y sin sesión no se pierde', (tester) async {
    final t = armar(conGuardia: false);
    await dejarListo(tester);
    await t.coordinador.iniciar();

    t.notificaciones.tocar(id);
    await tester.pump();

    expect(t.apertura.alertaId, id);
  });

  testWidgets('en frío, tocadaAlArrancar se trata como un toque', (tester) async {
    final t = armar(notificaciones: NotificacionesAlertaSimuladas(tocadaInicial: id));
    await dejarListo(tester);

    await t.coordinador.iniciar();

    expect(t.apertura.alertaId, id);
    expect(t.abiertos.fueAbierta(id), isTrue);
  });

  testWidgets('5a: en el listado no se publica notificación', (tester) async {
    final t = armar(ruta: AppRoutes.guardAlerts);
    await dejarListo(tester);
    await t.coordinador.iniciar();

    t.push.emitirEnPrimerPlano(const AvisoAlerta(alertaId: id, urgente: false));
    await tester.pump();

    expect(t.notificaciones.mostradas, isEmpty);
  });

  testWidgets('5b: fuera del listado se muestra sin pantalla completa', (tester) async {
    final t = armar(ruta: AppRoutes.guardHome);
    await dejarListo(tester);
    await t.coordinador.iniciar();

    t.push.emitirEnPrimerPlano(const AvisoAlerta(alertaId: id, urgente: false));
    await tester.pump();

    expect(t.notificaciones.mostradas, hasLength(1));
    expect(t.notificaciones.mostradas.single.pantallaCompleta, isFalse);
  });

  testWidgets('5c: en el detalle de esa misma alerta no se muestra', (tester) async {
    final t = armar(ruta: AppRoutes.guardAlertDetail(id));
    await dejarListo(tester);
    await t.coordinador.iniciar();

    t.push.emitirEnPrimerPlano(const AvisoAlerta(alertaId: id, urgente: false));
    await tester.pump();

    expect(t.notificaciones.mostradas, isEmpty);
  });

  testWidgets('5d: un aviso ya abierto no se vuelve a mostrar', (tester) async {
    final t = armar();
    await dejarListo(tester);
    await t.coordinador.iniciar();
    t.abiertos.marcar(id);

    t.push.emitirEnPrimerPlano(const AvisoAlerta(alertaId: id, urgente: false));
    await tester.pump();

    expect(t.notificaciones.mostradas, isEmpty);
  });

  testWidgets('5e: con el reloj adelantado sí se muestra', (tester) async {
    final t = armar();
    await dejarListo(tester);
    await t.coordinador.iniciar();

    t.push.emitirEnPrimerPlano(
      AvisoAlerta(alertaId: id, urgente: false, expiraEn: DateTime.utc(2020, 1, 1)),
    );
    await tester.pump();

    expect(t.notificaciones.mostradas, hasLength(1));
  });

  testWidgets('8 y 18c: al cerrar sesión con la alarma activa se suelta y se retira todo', (tester) async {
    final t = armar(pantalla: PantallaBloqueoSimulada(bloqueada: true));
    await dejarListo(tester);
    await t.coordinador.iniciar();
    t.notificaciones.tocar(id);
    await tester.pump();
    await tester.pump();
    expect(t.alarma.activa, isTrue);

    await t.sesion.cerrarSesion();
    await tester.pump();

    expect(t.notificaciones.retiradasTodas, 1);
    expect(t.apertura.alertaId, isNull);
    expect(t.abiertos.ids, isEmpty);
    expect(t.alarma.activa, isFalse);
    expect(t.pantalla.llamadas, contains('soltarSobreBloqueo'));
  });

  testWidgets('11: con el teléfono bloqueado se activa la alarma y no se navega', (tester) async {
    final t = armar(pantalla: PantallaBloqueoSimulada(bloqueada: true));
    await dejarListo(tester);
    await t.coordinador.iniciar();

    t.notificaciones.tocar(id);
    await tester.pump();
    await tester.pump();

    expect(t.alarma.activa, isTrue);
    expect(t.apertura.alertaId, isNull);
    expect(t.pantalla.llamadas, contains('mostrarSobreBloqueo'));

    await t.alarma.verAlerta();
    await tester.pump();

    expect(t.apertura.alertaId, id);
    expect(t.alarma.activa, isFalse);
  });

  testWidgets('14: tocadaAlArrancar con bloqueo deja la alarma activa antes del primer frame', (tester) async {
    final t = armar(
      notificaciones: NotificacionesAlertaSimuladas(tocadaInicial: id),
      pantalla: PantallaBloqueoSimulada(bloqueada: true),
    );

    await t.coordinador.iniciar();

    expect(t.alarma.activa, isTrue);
    expect(t.apertura.alertaId, isNull);
    await dejarListo(tester);
    await tester.pump();
    expect(t.pantalla.llamadas, contains('mostrarSobreBloqueo'));
  });

  testWidgets('18d y 20b: un alert_closed retira el aviso y apaga la alarma activa', (tester) async {
    final t = armar(pantalla: PantallaBloqueoSimulada(bloqueada: true));
    await dejarListo(tester);
    await t.coordinador.iniciar();
    t.notificaciones.tocar(id);
    await tester.pump();
    await tester.pump();

    t.push.emitirCierre(const CierreAviso(alertaId: id));
    await tester.pump();

    expect(t.notificaciones.retiradas, contains(id));
    expect(t.alarma.activa, isFalse);
    expect(t.pantalla.llamadas, contains('soltarSobreBloqueo'));
  });

  test('22: el arranque no espera más de 3 s a los avisos', () {
    fakeAsync((async) {
      final pendiente = Completer<void>();
      final t = armar(
        notificaciones: NotificacionesAlertaSimuladas(
          prepararPendiente: pendiente.future,
          tocadaInicial: id,
        ),
        pantalla: PantallaBloqueoSimulada(bloqueada: true),
      );
      var termino = false;

      iniciarAvisosAlArrancar(t.coordinador).then((_) => termino = true);
      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(termino, isFalse, reason: 'todavía no vencen los 3 s');

      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();

      expect(termino, isTrue);
      expect(t.alarma.activa, isFalse);
      expect(t.apertura.alertaId, isNull);

      pendiente.complete();
      async.flushMicrotasks();

      expect(t.notificaciones.preparadas, 1, reason: 'iniciar no se llamó dos veces');
      expect(t.alarma.activa, isTrue);
      expect(t.apertura.alertaId, isNull);

      t.coordinador.dispose();
    });
  });

  test('22: si preparar lanza, el arranque termina sin lanzar', () {
    fakeAsync((async) {
      final t = armar(
        notificaciones: NotificacionesAlertaSimuladas(prepararFalla: true, tocadaInicial: id),
        pantalla: PantallaBloqueoSimulada(bloqueada: true),
      );
      var termino = false;

      iniciarAvisosAlArrancar(t.coordinador).then((_) => termino = true);
      async.flushMicrotasks();

      expect(termino, isTrue);
      expect(t.alarma.activa, isFalse);
      expect(t.apertura.alertaId, isNull);
      t.coordinador.dispose();
    });
  });
}
