// G-07 Registro de llegada — "Llegué" solo dentro de la geocerca.
// G-06: escena del mapa y fin del seguimiento cuando la alerta termina.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/abridor_enlaces.dart';
import 'package:safelink/datos/memoria_sesion_guardada.dart';
import 'package:safelink/datos/proveedor_ruta.dart';
import 'package:safelink/datos/sensores_simulados.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/comun/estado_vista.dart';
import 'package:safelink/presentacion/guardia/navegacion_view_model.dart';
import 'package:safelink/presentacion/guardia/seguimiento_guardia.dart';
import 'package:safelink/presentacion/sesion/sesion_view_model.dart';

import 'espias.dart';

void main() {
  const config = Configuracion(radioGeocercaMetros: 50);
  const lejos = PuntoGeo(18.8500, -99.1800); // ~1.1 km
  const cerca = PuntoGeo(18.8403, -99.1800); // ~33 m

  Future<(NavegacionViewModel, AlertaGuardiaEspia)> crear(PuntoGeo ubicacion) async {
    final repo = AlertaGuardiaEspia(alerta: alertaPrueba(estado: EstadoAlerta.enAtencion), guardia: guardiaPrueba(ubicacion: ubicacion));
    final vm = NavegacionViewModel(repo, 'alt-1', config: config);
    await vm.iniciar();
    await Future<void>.delayed(Duration.zero); // primer evento del stream
    return (vm, repo);
  }

  test('"Llegué" deshabilitado fuera de la geocerca y no llama al repositorio', () async {
    final (vm, repo) = await crear(lejos);

    expect(vm.dentroDeGeocerca, isFalse);
    expect(vm.puedeMarcarLlegada, isFalse);
    expect(vm.metrosRestantes, greaterThan(1000));

    await vm.marcarLlegada();
    expect(repo.llegadas, isEmpty);
    expect(vm.mensaje, 'Aún no estás en el punto de la alerta');
    vm.dispose();
  });

  test('dentro de la geocerca se habilita y registra la llegada', () async {
    final (vm, repo) = await crear(cerca);

    expect(vm.puedeMarcarLlegada, isTrue);
    await vm.marcarLlegada();
    expect(repo.llegadas, ['alt-1']);
    vm.dispose();
  });

  test('simular acercamiento avanza la ubicación hacia la alerta', () async {
    final (vm, repo) = await crear(lejos);
    final antes = vm.distancia!;

    await vm.simularAcercamiento();

    expect(repo.ubicaciones, hasLength(1));
    expect(vm.distancia, closeTo(antes * 0.4, 5));
    vm.dispose();
  });

  group('CR-F03 · con la API real la posición sale del GPS', () {
    const configReal = Configuracion(radioGeocercaMetros: 50, modoDemo: false);
    const afuera = PuntoGeo(18.8390, -99.1800); // ~111 m al sur de la alerta
    late UbicacionSimulada gps;
    late SeguimientoGuardia seguimiento;

    SesionViewModel sesionGuardia() =>
        SesionViewModel(AuthEspia(usuarioActual: usuarioPrueba(rol: RolUsuario.guardia)), MemoriaSesionGuardada());

    Future<(NavegacionViewModel, AlertaGuardiaEspia)> crearReal({required PuntoGeo perfil}) async {
      final repo = AlertaGuardiaEspia(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion),
        guardia: guardiaPrueba(ubicacion: perfil),
      );
      gps = UbicacionSimulada(inicial: afuera, paso: 0.0008); // un paso = ~89 m al norte
      seguimiento = SeguimientoGuardia(alertas: repo, ubicacion: gps, sesion: sesionGuardia())..iniciar();
      await Future<void>.delayed(const Duration(milliseconds: 10)); // lectura inicial del GPS
      final vm = NavegacionViewModel(repo, 'alt-1', config: configReal, seguimiento: seguimiento);
      await vm.iniciar();
      await Future<void>.delayed(Duration.zero);
      return (vm, repo);
    }

    tearDown(() {
      seguimiento.dispose();
      gps.dispose();
    });

    test('manda el GPS sobre la última ubicación guardada en el servidor', () async {
      final (vm, _) = await crearReal(perfil: cerca); // el servidor cree que ya está cerca

      expect(vm.miUbicacion, afuera);
      expect(vm.puedeMarcarLlegada, isFalse, reason: 'la geocerca usa la posición real, no la guardada');
      vm.dispose();
    });

    test('al caminar hacia la alerta se habilita "Llegué"', () async {
      final (vm, repo) = await crearReal(perfil: lejos);
      expect(vm.puedeMarcarLlegada, isFalse);

      gps.mover();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(vm.distancia, lessThan(50));
      expect(vm.puedeMarcarLlegada, isTrue);
      final enviadasAntes = repo.ubicaciones.length;
      await vm.marcarLlegada();
      expect(repo.llegadas, ['alt-1']);
      expect(
        repo.ubicaciones,
        hasLength(enviadasAntes + 1),
        reason: 'antes de la llegada se manda la posición de ahora: el servidor valida con esa',
      );
      expect(repo.ubicaciones.last, vm.miUbicacion);
      vm.dispose();
    });

    test('si la pantalla se cierra mientras carga, no queda escuchando el GPS', () async {
      final repo = AlertaGuardiaEspia(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion),
        guardia: guardiaPrueba(ubicacion: lejos),
      );
      gps = UbicacionSimulada(inicial: afuera, paso: 0.0008);
      seguimiento = SeguimientoGuardia(alertas: repo, ubicacion: gps, sesion: sesionGuardia())..iniciar();
      final vm = NavegacionViewModel(repo, 'alt-1', config: configReal, seguimiento: seguimiento);

      final carga = vm.iniciar();
      vm.dispose(); // se salió antes de que respondiera el perfil
      await carga;
      final antes = vm.miUbicacion;
      gps.mover();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(vm.miUbicacion, antes, reason: 'el ViewModel desechado ya no recibe posiciones');
    });

    test('"Simular acercamiento" no hace nada fuera del modo demo', () async {
      final (vm, repo) = await crearReal(perfil: lejos);
      final enviadasAntes = repo.ubicaciones.length;
      final antes = vm.miUbicacion;

      await vm.simularAcercamiento();

      expect(vm.miUbicacion, antes);
      expect(repo.ubicaciones, hasLength(enviadasAntes), reason: 'no manda una posición falsa al servidor');
      vm.dispose();
    });
  });

  group('G-06 · ruta y tiempo estimado (CR-F04)', () {
    test('la dirección de Google Maps lleva el punto de la alerta como destino', () {
      final url = NavegacionViewModel.urlRuta(const PuntoGeo(18.84, -99.18));

      expect(url.toString(), 'https://www.google.com/maps/dir/?api=1&destination=18.84%2C-99.18');
    });

    test('"Abrir en Google Maps" abre la ruta hacia la alerta', () async {
      final enlaces = AbridorEnlacesSimulado();
      final repo = AlertaGuardiaEspia(alerta: alertaPrueba(estado: EstadoAlerta.enAtencion), guardia: guardiaPrueba(ubicacion: lejos));
      final vm = NavegacionViewModel(repo, 'alt-1', config: config, enlaces: enlaces);
      await vm.iniciar();
      await Future<void>.delayed(Duration.zero);

      await vm.abrirEnGoogleMaps();

      expect(enlaces.abiertos, [NavegacionViewModel.urlRuta(puntoAlerta)]);
      expect(vm.mensaje, isNull);
      vm.dispose();
    });

    test('si no se puede abrir, avisa en español y la pantalla sigue', () async {
      final repo = AlertaGuardiaEspia(alerta: alertaPrueba(estado: EstadoAlerta.enAtencion), guardia: guardiaPrueba(ubicacion: lejos));
      final vm = NavegacionViewModel(repo, 'alt-1', config: config, enlaces: AbridorEnlacesSimulado(falla: true));
      await vm.iniciar();
      await Future<void>.delayed(Duration.zero);

      await vm.abrirEnGoogleMaps();

      expect(vm.mensaje, 'No se pudo abrir Google Maps. Revisa que esté instalado.');
      expect(vm.estado, isA<Listo<Alerta>>());
      vm.dispose();
    });

    test('sin ubicación del usuario no intenta abrir nada', () async {
      final enlaces = AbridorEnlacesSimulado();
      final repo = AlertaGuardiaEspia(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: null),
        guardia: guardiaPrueba(ubicacion: lejos),
      );
      final vm = NavegacionViewModel(repo, 'alt-1', config: config, enlaces: enlaces);
      await vm.iniciar();
      await Future<void>.delayed(Duration.zero);

      await vm.abrirEnGoogleMaps();

      expect(enlaces.abiertos, isEmpty);
      expect(vm.mensaje, isNotNull);
      vm.dispose();
    });

    test('el tiempo estimado baja con la distancia y usa la velocidad configurada', () async {
      const conVelocidad = Configuracion(radioGeocercaMetros: 50, metrosPorMinutoGuardia: 250);
      final repo = AlertaGuardiaEspia(alerta: alertaPrueba(estado: EstadoAlerta.enAtencion), guardia: guardiaPrueba(ubicacion: lejos));
      final vm = NavegacionViewModel(repo, 'alt-1', config: conVelocidad);
      expect(vm.segundosEstimados, isNull, reason: 'sin posiciones todavía no hay estimado');
      await vm.iniciar();
      await Future<void>.delayed(Duration.zero);

      final esperado = ReglaEta.segundos(distanciaMetros: vm.distancia!, metrosPorMinutoGuardia: 250);
      expect(vm.segundosEstimados, esperado);
      expect(vm.segundosEstimados, greaterThan(0));
      vm.dispose();
    });
  });

  group('G-06 · escena del mapa y fin del seguimiento', () {
    const usuario1 = PuntoGeo(18.8400, -99.1800);
    const usuario2 = PuntoGeo(18.8415, -99.1790);
    const guardia1 = PuntoGeo(18.8410, -99.1800);
    const guardia2 = PuntoGeo(18.8430, -99.1780);

    late bool sseCancelado;
    late bool gpsCancelado;
    late StreamController<Alerta> sse;
    late _RepoConStream repo;
    late _SeguimientoFalso gps;
    late NavegacionViewModel vm;

    setUp(() {
      sseCancelado = false;
      gpsCancelado = false;
      sse = StreamController<Alerta>.broadcast(onCancel: () => sseCancelado = true);
      repo = _RepoConStream(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1, rumbo: 90),
        guardia: guardiaPrueba(ubicacion: guardia1),
        control: sse,
      );
      gps = _SeguimientoFalso(alertas: repo, onCancel: () => gpsCancelado = true)
        ..ultimaPosicion = guardia1;
      vm = NavegacionViewModel(repo, 'alt-1', config: config, seguimiento: gps);
    });

    tearDown(() async {
      vm.dispose();
      gps.dispose();
      await sse.close();
    });

    test('mientras no llega la alerta no hay escena', () async {
      await vm.iniciar();

      expect(vm.escena, isNull);
    });

    test('la escena se recalcula con cada posición del usuario (SSE) y del guardia (GPS)', () async {
      await vm.iniciar();
      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1, rumbo: 90));
      await Future<void>.delayed(Duration.zero);

      final inicial = vm.escena!;
      expect(inicial.puntos.first.tipo, TipoPuntoMapa.usuario);
      expect(inicial.puntos.first.posicion, usuario1);
      expect(inicial.puntos.first.rumbo, 90);
      expect(inicial.puntos.last.tipo, TipoPuntoMapa.guardia);
      expect(inicial.puntos.last.posicion, guardia1);
      expect(inicial.radioGeocercaMetros, 50);
      expect(inicial.faltaUbicacionUsuario, isFalse);
      expect(inicial.faltaUbicacionGuardia, isFalse);

      gps.emitir(guardia2);
      await Future<void>.delayed(Duration.zero);

      final conGps = vm.escena!;
      expect(conGps.puntos.last.posicion, guardia2);
      expect(conGps.puntos.first.posicion, usuario1);
      expect(conGps, isNot(inicial));

      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario2, rumbo: 90));
      await Future<void>.delayed(Duration.zero);

      final conSse = vm.escena!;
      expect(conSse.puntos.first.posicion, usuario2);
      expect(conSse.puntos.last.posicion, guardia2);
      expect(conSse, isNot(conGps));
    });

    for (final terminal in [
      EstadoAlerta.cerrada,
      EstadoAlerta.sinRespuesta,
      EstadoAlerta.escalada,
      EstadoAlerta.resueltaPorAdmin,
    ]) {
      test('con ${terminal.name} se detiene el SSE y el GPS y no se vuelve a suscribir', () async {
        await vm.iniciar();
        sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1, rumbo: 90));
        await Future<void>.delayed(Duration.zero);

        sse.add(alertaPrueba(estado: terminal, ubicacion: usuario1, rumbo: 90));
        await Future<void>.delayed(Duration.zero);

        expect(vm.seguimientoDetenido, isTrue);
        expect(sseCancelado, isTrue);
        expect(gpsCancelado, isTrue);

        final antes = vm.escena!;
        gps.emitir(guardia2);
        sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario2, rumbo: 90));
        await Future<void>.delayed(Duration.zero);
        expect(vm.escena, antes, reason: 'posiciones posteriores ya no cambian la escena');

        await vm.iniciar();
        await Future<void>.delayed(Duration.zero);
        expect(sse.hasListener, isFalse, reason: 'una alerta terminal no se vuelve a escuchar');
        expect(vm.seguimientoDetenido, isTrue);
      });
    }

    test('con guardiaEnLugar el GPS se detiene y el SSE sigue hasta el cierre', () async {
      await vm.iniciar();
      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1, rumbo: 90));
      await Future<void>.delayed(Duration.zero);

      sse.add(alertaPrueba(estado: EstadoAlerta.guardiaEnLugar, ubicacion: usuario1, rumbo: 90));
      await Future<void>.delayed(Duration.zero);

      expect(vm.seguimientoDetenido, isFalse);
      expect(gpsCancelado, isTrue);
      expect(sseCancelado, isFalse);
      expect(sse.hasListener, isTrue);

      final antes = vm.escena!;
      gps.emitir(guardia2);
      await Future<void>.delayed(Duration.zero);
      expect(vm.escena, antes);

      sse.add(alertaPrueba(estado: EstadoAlerta.cerrada, ubicacion: usuario1, rumbo: 90));
      await Future<void>.delayed(Duration.zero);

      expect(vm.seguimientoDetenido, isTrue);
      expect(sseCancelado, isTrue);
    });

    test('un error del SSE no da la alerta por terminada', () async {
      await vm.iniciar();
      sse.addError(const ErrorDominio('sse', 'Se perdió la conexión'));
      await Future<void>.delayed(Duration.zero);

      expect(vm.estado, isA<ErrorVista>());
      expect(vm.seguimientoDetenido, isFalse);
      expect(gpsCancelado, isFalse);
    });
  });

  group('G-06 · ruta (LOGIC-04)', () {
    const usuario1 = PuntoGeo(18.8400, -99.1800);
    const usuario2 = PuntoGeo(18.8415, -99.1790);
    const usuarioCerca = PuntoGeo(18.8401, -99.1800); // ~11 m
    const guardia1 = PuntoGeo(18.8410, -99.1800);

    test('por defecto la ruta es una línea recta del guardia al usuario', () async {
      final (vm, _) = await crear(cerca);
      await Future<void>.delayed(Duration.zero);

      expect(vm.ruta, isNotNull);
      expect(vm.ruta!.fuente, FuenteRuta.lineaRecta);
      expect(vm.ruta!.origen, cerca);
      expect(vm.ruta!.destino, puntoAlerta);
      expect(vm.escena!.ruta, vm.ruta);
      vm.dispose();
    });

    test('la ruta termina en la posición nueva del usuario (SSE)', () async {
      final sse = StreamController<Alerta>.broadcast();
      final repo = _RepoConStream(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1),
        guardia: guardiaPrueba(ubicacion: guardia1),
        control: sse,
      );
      final vm = NavegacionViewModel(repo, 'alt-1', config: config);
      await vm.iniciar();
      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1));
      await Future<void>.delayed(Duration.zero);
      expect(vm.ruta!.destino, usuario1);

      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario2));
      await Future<void>.delayed(Duration.zero);

      expect(vm.ruta!.destino, usuario2);
      expect(vm.ruta!.origen, guardia1);
      vm.dispose();
      await sse.close();
    });

    test('un solo cálculo en vuelo y el resultado viejo no pisa el nuevo', () async {
      final sse = StreamController<Alerta>.broadcast();
      final repo = _RepoConStream(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1),
        guardia: guardiaPrueba(ubicacion: guardia1),
        control: sse,
      );
      final rutas = ProveedorRutaSimulado(usaRed: true, automatico: false);
      final vm = NavegacionViewModel(repo, 'alt-1', config: config, rutas: rutas);
      await vm.iniciar();
      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1));
      await Future<void>.delayed(Duration.zero);

      expect(rutas.llamadas, 1);
      expect(rutas.pendientes, 1);
      expect(vm.ruta!.fuente, FuenteRuta.lineaRecta);

      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario2));
      await Future<void>.delayed(Duration.zero);

      expect(rutas.llamadas, 1, reason: 'no hay dos cálculos en vuelo');
      expect(rutas.pendientes, 1, reason: 'la posición nueva espera');
      expect(vm.ruta!.destino, usuario2, reason: 'mientras tanto se ve la línea recta actual');

      rutas.responder(RutaCalculada(puntos: [guardia1, usuario1], fuente: FuenteRuta.calles));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(rutas.llamadas, 2, reason: 'al terminar se pide la última posición');
      expect(vm.ruta!.fuente, FuenteRuta.lineaRecta, reason: 'el resultado viejo se descarta');
      expect(vm.ruta!.destino, usuario2);

      rutas.responder(RutaCalculada(puntos: [guardia1, usuario2], fuente: FuenteRuta.calles));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(vm.ruta!.fuente, FuenteRuta.calles);
      expect(vm.ruta!.destino, usuario2);
      vm.dispose();
      await sse.close();
    });

    test('con red, menos de 25 m no calcula antes de 15 s', () {
      fakeAsync((async) {
        var ahora = DateTime(2026, 11, 28, 10);
        final sse = StreamController<Alerta>(sync: true);
        final repo = _RepoConStream(
          alerta: alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1),
          guardia: guardiaPrueba(ubicacion: guardia1),
          control: sse,
        );
        final rutas = ProveedorRutaSimulado(usaRed: true);
        final vm = NavegacionViewModel(repo, 'alt-1', config: config, rutas: rutas, reloj: () => ahora);

        vm.iniciar();
        async.flushMicrotasks();
        sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1));
        async.flushMicrotasks();
        expect(rutas.llamadas, 1);

        sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuarioCerca));
        async.flushMicrotasks();
        expect(rutas.llamadas, 1, reason: 'el movimiento es menor a 25 m');

        ahora = ahora.add(const Duration(seconds: 15));
        async.elapse(const Duration(seconds: 15));
        async.flushMicrotasks();
        expect(rutas.llamadas, 2, reason: 'a los 15 s se refresca la ruta');

        vm.dispose();
        sse.close();
      });
    });

    test('al terminar la alerta no se piden más cálculos ni cambia la ruta', () async {
      final sse = StreamController<Alerta>.broadcast();
      final repo = _RepoConStream(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1),
        guardia: guardiaPrueba(ubicacion: guardia1),
        control: sse,
      );
      final rutas = ProveedorRutaSimulado(usaRed: true, automatico: false);
      final vm = NavegacionViewModel(repo, 'alt-1', config: config, rutas: rutas);
      await vm.iniciar();
      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1));
      await Future<void>.delayed(Duration.zero);
      final rutaAntes = vm.ruta!;
      var notificaciones = 0;
      vm.addListener(() => notificaciones++);

      sse.add(alertaPrueba(estado: EstadoAlerta.cerrada, ubicacion: usuario1));
      await Future<void>.delayed(Duration.zero);
      final notificacionesAntes = notificaciones;

      rutas.responder(RutaCalculada(puntos: [guardia1, usuario1], fuente: FuenteRuta.calles));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(vm.ruta, rutaAntes);
      expect(notificaciones, notificacionesAntes);
      expect(rutas.llamadas, 1);

      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario2));
      await Future<void>.delayed(Duration.zero);
      expect(rutas.llamadas, 1);
      vm.dispose();
      await sse.close();
    });

    test('un resultado tardío después de dispose no cambia la ruta', () async {
      final sse = StreamController<Alerta>.broadcast();
      final repo = _RepoConStream(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1),
        guardia: guardiaPrueba(ubicacion: guardia1),
        control: sse,
      );
      final rutas = ProveedorRutaSimulado(usaRed: true, automatico: false);
      final vm = NavegacionViewModel(repo, 'alt-1', config: config, rutas: rutas);
      await vm.iniciar();
      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1));
      await Future<void>.delayed(Duration.zero);
      final rutaAntes = vm.ruta!;

      vm.dispose();
      rutas.responder(RutaCalculada(puntos: [guardia1, usuario1], fuente: FuenteRuta.calles));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(vm.ruta, rutaAntes);
      await sse.close();
    });

    test('la distancia y el ETA siguen en línea recta aunque la ruta sea por calles', () async {
      final sse = StreamController<Alerta>.broadcast();
      final repo = _RepoConStream(
        alerta: alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1),
        guardia: guardiaPrueba(ubicacion: guardia1),
        control: sse,
      );
      final rutas = ProveedorRutaSimulado(usaRed: true);
      final vm = NavegacionViewModel(repo, 'alt-1', config: config, rutas: rutas);
      await vm.iniciar();
      sse.add(alertaPrueba(estado: EstadoAlerta.enAtencion, ubicacion: usuario1));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(vm.ruta!.fuente, FuenteRuta.calles);
      expect(vm.distancia, ReglaGeocerca.distanciaMetros(guardia1, usuario1));
      expect(
        vm.segundosEstimados,
        ReglaEta.segundos(
          distanciaMetros: ReglaGeocerca.distanciaMetros(guardia1, usuario1),
          metrosPorMinutoGuardia: config.metrosPorMinutoGuardia,
        ),
      );
      vm.dispose();
      await sse.close();
    });
  });
}

class _RepoConStream extends AlertaGuardiaEspia {
  _RepoConStream({required super.alerta, required super.guardia, required this.control});

  final StreamController<Alerta> control;

  @override
  Stream<Alerta> escucharAlerta(String alertaId) => control.stream;
}

/// Doble del GPS: expone un stream propio y avisa cuando la navegación deja de escucharlo.
class _SeguimientoFalso extends SeguimientoGuardia {
  _SeguimientoFalso({required AlertaGuardiaEspia alertas, this.onCancel})
      : super(
          alertas: alertas,
          ubicacion: UbicacionSimulada(inicial: puntoAlerta),
          sesion: SesionViewModel(
            AuthEspia(usuarioActual: usuarioPrueba(rol: RolUsuario.guardia)),
            MemoriaSesionGuardada(),
          ),
        ) {
    control = StreamController<PuntoGeo>.broadcast(onCancel: onCancel);
  }

  final void Function()? onCancel;
  late final StreamController<PuntoGeo> control;

  @override
  Stream<PuntoGeo> get posiciones => control.stream;

  void emitir(PuntoGeo p) {
    ultimaPosicion = p;
    control.add(p);
  }

  @override
  void dispose() {
    control.close();
    super.dispose();
  }
}
