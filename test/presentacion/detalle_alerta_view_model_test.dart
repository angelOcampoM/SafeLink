// G-04 Detalle · G-05 Aceptación — ViewModel con repositorio espía.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/notificaciones_alerta.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/comun/estado_vista.dart';
import 'package:safelink/presentacion/guardia/detalle_alerta_view_model.dart';

import 'espias.dart';

void main() {
  const config = Configuracion(radioGeocercaMetros: 50);
  test('carga la alerta y calcula la distancia con el dominio', () async {
    final repo = AlertaGuardiaEspia(alerta: alertaPrueba(), guardia: guardiaPrueba(ubicacion: const PuntoGeo(18.8410, -99.1800)));
    final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config, reloj: () => ahoraPrueba);

    await vm.cargar();

    expect(vm.estado, isA<Listo<DetalleAlerta>>());
    expect(vm.distancia, closeTo(111, 1));
    expect(vm.puedeAceptar, isTrue);
  });

  test('aceptar una alerta que otro guardia ya tomó muestra el error', () async {
    final repo = AlertaGuardiaEspia(alerta: alertaPrueba(), guardia: guardiaPrueba(), fallaAceptar: const AlertaTomadaError());
    final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config);
    await vm.cargar();

    final ok = await vm.aceptar();

    expect(ok, isFalse);
    expect(vm.error, 'Otro guardia ya aceptó esta alerta');
    expect(vm.alertaTomada, isTrue);
    expect(vm.aceptando, isFalse);
  });

  test('si la alerta ya no busca guardia, ni siquiera llama al repositorio', () async {
    final repo = AlertaGuardiaEspia(alerta: alertaPrueba(estado: EstadoAlerta.enAtencion), guardia: guardiaPrueba());
    final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config);
    await vm.cargar();

    expect(vm.puedeAceptar, isFalse);
    final ok = await vm.aceptar();

    expect(ok, isFalse);
    expect(vm.error, 'Otro guardia ya aceptó esta alerta');
    expect(repo.aceptadas, isEmpty);
  });

  test('aceptar con éxito', () async {
    final repo = AlertaGuardiaEspia(alerta: alertaPrueba(), guardia: guardiaPrueba());
    final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config);
    await vm.cargar();

    expect(await vm.aceptar(), isTrue);
    expect(repo.aceptadas, ['alt-1']);
    expect(vm.error, isNull);
  });

  group('G-04 · escena del mapa', () {
    test('el usuario va primero, con el rumbo normalizado, y el guardia después', () async {
      final repo = AlertaGuardiaEspia(
        alerta: alertaPrueba(ubicacion: const PuntoGeo(18.8400, -99.1800), rumbo: 370),
        guardia: guardiaPrueba(ubicacion: const PuntoGeo(18.8410, -99.1800)),
      );
      final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config);

      await vm.cargar();

      final escena = vm.escena!;
      expect(escena.puntos, hasLength(2));
      expect(escena.puntos.first.tipo, TipoPuntoMapa.usuario);
      expect(escena.puntos.first.posicion, const PuntoGeo(18.8400, -99.1800));
      expect(escena.puntos.first.rumbo, 10);
      expect(escena.puntos.last.tipo, TipoPuntoMapa.guardia);
      expect(escena.puntos.last.posicion, const PuntoGeo(18.8410, -99.1800));
      expect(escena.radioGeocercaMetros, 50);
      expect(escena.faltaUbicacionUsuario, isFalse);
      expect(escena.faltaUbicacionGuardia, isFalse);
      expect(escena.centro, const PuntoGeo(18.8400, -99.1800));
    });

    test('sin rumbo el punto del usuario también lo lleva en null', () async {
      final repo = AlertaGuardiaEspia(
        alerta: alertaPrueba(ubicacion: const PuntoGeo(18.8400, -99.1800)),
        guardia: guardiaPrueba(ubicacion: const PuntoGeo(18.8410, -99.1800)),
      );
      final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config);

      await vm.cargar();

      expect(vm.escena!.puntos.first.rumbo, isNull);
    });

    test('sin ubicaciones no se inventa ningún punto en (0,0)', () async {
      final repo = AlertaGuardiaEspia(alerta: alertaPrueba(ubicacion: null), guardia: guardiaPrueba());
      final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config);

      await vm.cargar();

      final escena = vm.escena!;
      expect(escena.vacia, isTrue);
      expect(escena.puntos, isEmpty);
      expect(escena.puntos.where((p) => p.posicion == const PuntoGeo(0, 0)), isEmpty);
      expect(escena.faltaUbicacionUsuario, isTrue);
      expect(escena.faltaUbicacionGuardia, isTrue);
      expect(escena.centro, isNull);
    });

    test('mientras carga no hay escena', () {
      final repo = AlertaGuardiaEspia(alerta: alertaPrueba(), guardia: guardiaPrueba());
      final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config);

      expect(vm.escena, isNull);
    });
  });

  group('G-02 · notificación y alerta no disponible (LOGIC-02)', () {
    test('7: con NoEncontradoError, noDisponible es true y el estado sigue en error', () async {
      final vm = DetalleAlertaViewModel(_RepoNoEncontrado(), 'alt-1', config: config);

      await vm.cargar();

      expect(vm.noDisponible, isTrue);
      expect(vm.estado, isA<ErrorVista>());
    });

    test('al cargar bien se retira la notificación de esa alerta', () async {
      final notificaciones = NotificacionesAlertaSimuladas();
      final repo = AlertaGuardiaEspia(alerta: alertaPrueba(), guardia: guardiaPrueba());
      final vm = DetalleAlertaViewModel(repo, 'alt-1', config: config, notificaciones: notificaciones);

      await vm.cargar();

      expect(vm.noDisponible, isFalse);
      expect(notificaciones.retiradas, ['alt-1']);
    });
  });
}

class _RepoNoEncontrado extends AlertaGuardiaEspia {
  _RepoNoEncontrado() : super(alerta: alertaPrueba(), guardia: guardiaPrueba());

  @override
  Future<Alerta> obtenerAlerta(String alertaId) async => throw const NoEncontradoError();
}
