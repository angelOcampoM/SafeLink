// G-02 Recepción (banner "Alerta entrante") · G-03 Listado — con la base en memoria.
import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/avisos_push.dart';
import 'package:safelink/datos/memoria_sesion_guardada.dart';
import 'package:safelink/datos/memoria_alerta_guardia_repository.dart';
import 'package:safelink/datos/memoria_auth_repository.dart';
import 'package:safelink/datos/memoria_base_datos.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/comun/estado_vista.dart';
import 'package:safelink/presentacion/guardia/coordinador_avisos.dart';
import 'package:safelink/presentacion/guardia/listado_alertas_view_model.dart';
import 'package:safelink/presentacion/sesion/sesion_view_model.dart';

import 'espias.dart';

void main() {
  test('cuando llega una alerta nueva aparece como "entrante" y el listado se actualiza solo', () async {
    final db = MemoriaBaseDatos(reloj: () => ahoraPrueba, latencia: Duration.zero, azar: Random(3));
    db.usuarioActualId = 'grd-1';
    final vm = ListadoAlertasViewModel(MemoriaAlertaGuardiaRepository(db), SesionViewModel(MemoriaAuthRepository(db), MemoriaSesionGuardada()), reloj: () => ahoraPrueba);

    await vm.iniciar();
    await Future<void>.delayed(Duration.zero);
    final antes = vm.estado.datos!.length;
    expect(vm.entrante, isNull, reason: 'lo que ya estaba al abrir no es "entrante"');

    final nueva = db.simularNuevaAlerta()!;
    await Future<void>.delayed(Duration.zero);

    expect(vm.estado, isA<Listo>());
    expect(vm.estado.datos!.length, antes + 1);
    expect(vm.entrante?.alerta.id, nueva.id);

    vm.descartarEntrante();
    expect(vm.entrante, isNull);
    vm.dispose();
    db.dispose();
  });

  test('un guardia fuera de turno no se suscribe y ve el motivo', () async {
    final db = MemoriaBaseDatos(reloj: () => ahoraPrueba, latencia: Duration.zero);
    db.usuarioActualId = 'grd-7';
    final vm = ListadoAlertasViewModel(MemoriaAlertaGuardiaRepository(db), SesionViewModel(MemoriaAuthRepository(db), MemoriaSesionGuardada()), reloj: () => ahoraPrueba);

    await vm.iniciar();

    expect(vm.motivoNoDisponible, contains('Tu turno es de'));
    expect(vm.estado, isA<Cargando>());
    vm.dispose();
    db.dispose();
  });

  group('G-02 · avisos y duplicados (LOGIC-02)', () {
    const concedido = EstadoAvisos(
      notificaciones: PermisoAviso.concedido,
      pantallaCompleta: PermisoAviso.concedido,
      bateria: PermisoAviso.concedido,
    );

    ListadoAlertasViewModel crear(
      _RepoLista repo, {
      NotificacionesAlertaSimuladas? notificaciones,
      RegistroAvisosAbiertos? abiertos,
      AvisosPush? push,
    }) =>
        ListadoAlertasViewModel(
          repo,
          SesionViewModel(AuthEspia(usuarioActual: usuarioPrueba(rol: RolUsuario.guardia)), MemoriaSesionGuardada()),
          notificaciones: notificaciones ?? NotificacionesAlertaSimuladas(estadoActual: concedido),
          abiertos: abiertos,
          push: push ?? AvisosPushSimulados(),
          reloj: () => ahoraPrueba,
        );

    test('6: una alerta abierta desde la notificación no se vuelve entrante', () async {
      final repo = _RepoLista();
      final abiertos = RegistroAvisosAbiertos();
      final vm = crear(repo, abiertos: abiertos);
      await vm.iniciar();
      repo.emitir([]);
      await Future<void>.delayed(Duration.zero);
      repo.emitir(['alt-1']);
      await Future<void>.delayed(Duration.zero);
      expect(vm.entrante?.alerta.id, 'alt-1');

      abiertos.marcar('alt-1');

      expect(vm.entrante, isNull);
      vm.dispose();
      await repo.cerrar();
    });

    test('6: notificación primero, SSE después: no aparece el banner', () async {
      final repo = _RepoLista();
      final abiertos = RegistroAvisosAbiertos();
      final vm = crear(repo, abiertos: abiertos);
      await vm.iniciar();
      repo.emitir([]);
      await Future<void>.delayed(Duration.zero);
      abiertos.marcar('alt-1');

      repo.emitir(['alt-1']);
      await Future<void>.delayed(Duration.zero);

      expect(vm.entrante, isNull);
      vm.dispose();
      await repo.cerrar();
    });

    test('12b: abrirEntrante retira la notificación y marca el aviso', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(estadoActual: concedido);
      final abiertos = RegistroAvisosAbiertos();
      final vm = crear(repo, notificaciones: notificaciones, abiertos: abiertos);
      await vm.iniciar();
      repo.emitir([]);
      await Future<void>.delayed(Duration.zero);
      repo.emitir(['alt-1']);
      await Future<void>.delayed(Duration.zero);

      await vm.abrirEntrante();

      expect(notificaciones.retiradas, ['alt-1']);
      expect(abiertos.fueAbierta('alt-1'), isTrue);
      expect(vm.entrante, isNull);
      vm.dispose();
      await repo.cerrar();
    });

    test('L1: el doble toque en Ver abre el aviso una sola vez', () async {
      final repo = _RepoLista();
      final notificaciones = _NotificacionesConRetiroPendiente();
      final abiertos = RegistroAvisosAbiertos();
      final vm = crear(repo, notificaciones: notificaciones, abiertos: abiertos);
      await vm.iniciar();
      repo.emitir([]);
      await Future<void>.delayed(Duration.zero);
      repo.emitir(['alt-1']);
      await Future<void>.delayed(Duration.zero);

      final primera = vm.abrirEntrante();
      final segunda = vm.abrirEntrante();
      notificaciones.retiro.complete();

      expect(notificaciones.retiradas, ['alt-1']);
      expect(await primera, isTrue);
      expect(await segunda, isFalse);
      expect(abiertos.fueAbierta('alt-1'), isTrue);
      expect(vm.entrante, isNull);
      vm.dispose();
      await repo.cerrar();
    });

    test('12c: descartarEntrante no retira la notificación', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(estadoActual: concedido);
      final vm = crear(repo, notificaciones: notificaciones);
      await vm.iniciar();
      repo.emitir(['alt-1']);
      await Future<void>.delayed(Duration.zero);

      vm.descartarEntrante();

      expect(vm.entrante, isNull);
      expect(notificaciones.retiradas, isEmpty);
      vm.dispose();
      await repo.cerrar();
    });

    test('20a: cada emisión retira las notificaciones que ya no están', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(estadoActual: concedido);
      final vm = crear(repo, notificaciones: notificaciones);
      await vm.iniciar();

      repo.emitir(['alt-1']);
      await Future<void>.delayed(Duration.zero);

      expect(notificaciones.retiradasSalvo, isNotEmpty);
      expect(notificaciones.retiradasSalvo.last, {'alt-1'});
      vm.dispose();
      await repo.cerrar();
    });

    test('20a: sin push no se llama a retirarSalvo', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(estadoActual: concedido);
      final vm = crear(repo, notificaciones: notificaciones, push: const AvisosPushApagados());
      await vm.iniciar();

      repo.emitir(['alt-1']);
      await Future<void>.delayed(Duration.zero);

      expect(notificaciones.retiradasSalvo, isEmpty);
      vm.dispose();
      await repo.cerrar();
    });

    test('15: sin push, revisarAvisos no consulta el estado', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(estadoActual: concedido);
      final vm = crear(repo, notificaciones: notificaciones, push: const AvisosPushApagados());

      await vm.revisarAvisos();

      expect(vm.avisos, EstadoAvisos.noAplica);
      expect(notificaciones.estadosLeidos, 0);
      vm.dispose();
      await repo.cerrar();
    });

    test('9 y 21: estado, banners y ajustes de pantalla completa y batería', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(
        estadoActual: const EstadoAvisos(
          notificaciones: PermisoAviso.concedido,
          pantallaCompleta: PermisoAviso.denegado,
          bateria: PermisoAviso.denegado,
        ),
      );
      final vm = crear(repo, notificaciones: notificaciones);
      await vm.revisarAvisos();

      expect(vm.mostrarAvisoPermisos, isTrue);
      expect(vm.faltaPantallaCompleta, isTrue);
      expect(vm.mostrarAvisoBateria, isTrue);
      expect(vm.avisos!.faltaAlgo, isTrue);

      await vm.abrirAjustesAvisos();
      expect(notificaciones.ajustesPantallaCompleta, 1);
      expect(notificaciones.ajustesNotificaciones, 0);

      await vm.abrirAjustesBateria();
      expect(notificaciones.ajustesBateria, 1);
      vm.dispose();
      await repo.cerrar();
    });

    test('9: si solo falta notificaciones, abre esos ajustes', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(
        estadoActual: const EstadoAvisos(
          notificaciones: PermisoAviso.denegado,
          pantallaCompleta: PermisoAviso.concedido,
          bateria: PermisoAviso.concedido,
        ),
      );
      final vm = crear(repo, notificaciones: notificaciones);
      await vm.revisarAvisos();

      await vm.abrirAjustesAvisos();

      expect(notificaciones.ajustesNotificaciones, 1);
      expect(notificaciones.ajustesPantallaCompleta, 0);
      vm.dispose();
      await repo.cerrar();
    });

    test('ambos denegados abre notificaciones', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(
        estadoActual: const EstadoAvisos(
          notificaciones: PermisoAviso.denegado,
          pantallaCompleta: PermisoAviso.denegado,
          bateria: PermisoAviso.concedido,
        ),
      );
      final vm = crear(repo, notificaciones: notificaciones);
      await vm.revisarAvisos();

      await vm.abrirAjustesAvisos();

      expect(notificaciones.ajustesNotificaciones, 1);
      expect(notificaciones.ajustesPantallaCompleta, 0);
      vm.dispose();
      await repo.cerrar();
    });

    test('solo pantalla completa denegada abre pantalla completa', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(
        estadoActual: const EstadoAvisos(
          notificaciones: PermisoAviso.concedido,
          pantallaCompleta: PermisoAviso.denegado,
          bateria: PermisoAviso.concedido,
        ),
      );
      final vm = crear(repo, notificaciones: notificaciones);
      await vm.revisarAvisos();

      await vm.abrirAjustesAvisos();

      expect(notificaciones.ajustesPantallaCompleta, 1);
      expect(notificaciones.ajustesNotificaciones, 0);
      vm.dispose();
      await repo.cerrar();
    });

    test('faltaNotificaciones solo es verdadera con las notificaciones denegadas', () async {
      final repo = _RepoLista();
      final notificaciones = NotificacionesAlertaSimuladas(
        estadoActual: const EstadoAvisos(
          notificaciones: PermisoAviso.concedido,
          pantallaCompleta: PermisoAviso.denegado,
          bateria: PermisoAviso.concedido,
        ),
      );
      final vm = crear(repo, notificaciones: notificaciones);
      await vm.revisarAvisos();

      expect(vm.faltaNotificaciones, isFalse);
      expect(vm.faltaPantallaCompleta, isTrue);

      notificaciones.estadoActual = const EstadoAvisos(
        notificaciones: PermisoAviso.denegado,
        pantallaCompleta: PermisoAviso.denegado,
        bateria: PermisoAviso.concedido,
      );
      await vm.revisarAvisos();

      expect(vm.faltaNotificaciones, isTrue);
      expect(vm.faltaPantallaCompleta, isTrue);
      vm.dispose();
      await repo.cerrar();
    });
  });
}

class _RepoLista extends AlertaGuardiaEspia {
  _RepoLista() : super(alerta: alertaPrueba(), guardia: guardiaPrueba());

  final _control = StreamController<List<AlertaPriorizada>>.broadcast();

  void emitir(List<String> ids) {
    _control.add([
      for (final id in ids) AlertaPriorizada(_alerta(id), 0, 0, 0),
    ]);
  }

  Future<void> cerrar() => _control.close();

  @override
  Stream<List<AlertaPriorizada>> escucharAlertasDisponibles() => _control.stream;
}

/// Doble de pruebas: el retiro queda pendiente hasta que la prueba lo libera.
class _NotificacionesConRetiroPendiente extends NotificacionesAlertaSimuladas {
  _NotificacionesConRetiroPendiente()
      : super(
          estadoActual: const EstadoAvisos(
            notificaciones: PermisoAviso.concedido,
            pantallaCompleta: PermisoAviso.concedido,
            bateria: PermisoAviso.concedido,
          ),
        );

  final retiro = Completer<void>();

  @override
  Future<void> retirar(String alertaId) async {
    retiradas.add(alertaId);
    await retiro.future;
  }
}

Alerta _alerta(String id) => Alerta(
      id: id,
      usuarioId: 'u-1',
      nombreUsuario: 'Fernanda Morales Gil',
      estado: EstadoAlerta.buscando,
      metodo: MetodoDisparo.toque,
      disparadaEn: ahoraPrueba,
      ubicacion: puntoAlerta,
    );
