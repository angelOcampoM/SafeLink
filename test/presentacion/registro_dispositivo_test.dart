// G-02 · D56: registro del token del dispositivo.
// Criterios 2, 3, 5 y 6b de LOGIC-01, más el 4b (correcciones B y F): el reintento del 429 espera
// lo que traiga `Retry-After` (aquí, el error ya tipado por la capa de datos), se cancela si la
// sesión cambia y es uno solo. C2 (DEC-10): antes de reenviar se confirma que sigue el mismo
// guardia.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/avisos_push.dart';
import 'package:safelink/datos/memoria_sesion_guardada.dart';
import 'package:safelink/dominio/dominio.dart';
import 'package:safelink/presentacion/guardia/registro_dispositivo.dart';
import 'package:safelink/presentacion/sesion/sesion_view_model.dart';

import 'espias.dart';

Usuario usuarioConId(String id, {RolUsuario rol = RolUsuario.guardia}) => Usuario(
      id: id,
      nombre: 'Guardia $id',
      correo: '$id@safelink.mx',
      telefono: '7770000000',
      rol: rol,
      creadoEn: ahoraPrueba,
    );

/// Repositorio que cuenta los intentos y falla con los errores configurados, uno por llamada.
class RepoToken extends AlertaGuardiaEspia {
  RepoToken({required super.alerta, required super.guardia, this.fallos = const []});

  final List<ErrorDominio> fallos;
  int _siguiente = 0;

  @override
  Future<void> registrarDispositivo(String token) async {
    tokensRegistrados.add(token);
    if (_siguiente < fallos.length) throw fallos[_siguiente++];
  }
}

/// Inicia sesión como el guardia indicado (el espía de siempre devuelve un usuario protegido).
class AuthGuardia extends AuthEspia {
  AuthGuardia({required this.guardia});

  final Usuario guardia;

  @override
  Future<Usuario> iniciarSesion({required String correo, required String contrasena}) async {
    llamadasLogin++;
    return usuarioActual = guardia;
  }
}

/// El cierre de sesión falla en el servidor, pero la sesión local se cierra igual.
class AuthLogoutQueFalla extends AuthEspia {
  AuthLogoutQueFalla({super.usuarioActual});

  @override
  Future<void> cerrarSesion() async {
    usuarioActual = null;
    throw const ServicioNoDisponibleError();
  }
}

/// Lo que la capa de datos entrega con `Retry-After: 30` (C-L01-3b).
final _espera30 = DemasiadasPeticionesError(const Duration(seconds: 30));

/// Un `ErrorDominio` genérico con el código, sin `reintentarEn`: espera 60 s.
const _demasiadas = ErrorDominio('TOO_MANY_REQUESTS', 'Demasiados intentos');

void main() {
  late AvisosPushSimulados push;
  late RepoToken repo;

  SesionViewModel sesionDe(AuthEspia auth) => SesionViewModel(auth, MemoriaSesionGuardada());

  setUp(() {
    push = AvisosPushSimulados(token: 'token-1');
    repo = RepoToken(alerta: alertaPrueba(), guardia: guardiaPrueba());
  });

  test('tras iniciarSesion de un guardia se registra el token una sola vez (criterio 2)', () {
    fakeAsync((async) {
      final sesion = sesionDe(AuthGuardia(guardia: usuarioConId('u-1')));
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, isEmpty);

      unawaited(sesion.iniciarSesion('g@safelink.mx', 'secreta'));
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1']);

      // Un refresh de la sesión conserva el usuario: no vuelve a registrar.
      unawaited(sesion.refrescar());
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1']);

      registro.dispose();
      push.cerrar();
    });
  });

  test('con un usuario protegido o un admin no se registra (criterio 3)', () {
    fakeAsync((async) {
      for (final rol in [RolUsuario.usuarioProtegido, RolUsuario.admin]) {
        final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1', rol: rol)));
        final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

        registro.iniciar();
        async.flushMicrotasks();

        registro.dispose();
      }
      expect(repo.tokensRegistrados, isEmpty);
      push.cerrar();
    });
  });

  test('sin push configurado no se habla con el servidor (regla 1)', () {
    fakeAsync((async) {
      push = AvisosPushSimulados(disponible: false);
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();

      expect(repo.tokensRegistrados, isEmpty);
      registro.dispose();
      push.cerrar();
    });
  });

  test('si el token rota se hace un nuevo PUT (criterio 3)', () {
    fakeAsync((async) {
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1']);

      push.emitirToken('token-2');
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1', 'token-2']);

      registro.dispose();
      push.cerrar();
    });
  });

  test('un 401 no reintenta (criterio 4)', () {
    fakeAsync((async) {
      repo = RepoToken(
        alerta: alertaPrueba(),
        guardia: guardiaPrueba(),
        fallos: [const SinSesionError(), const ErrorDominio('UNAUTHORIZED', 'Sesión revocada')],
      );
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 120));
      async.flushMicrotasks();

      expect(repo.tokensRegistrados, hasLength(1));
      registro.dispose();
      push.cerrar();
    });
  });

  test('un 400 o un fallo de red no reintentan (regla 5)', () {
    fakeAsync((async) {
      repo = RepoToken(
        alerta: alertaPrueba(),
        guardia: guardiaPrueba(),
        fallos: [const ErrorDominio('INVALID_STATE', 'Token mal formado'), const ServicioNoDisponibleError()],
      );
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 120));
      async.flushMicrotasks();

      expect(repo.tokensRegistrados, hasLength(1));
      registro.dispose();
      push.cerrar();
    });
  });

  test('(c) el mismo guardia reintenta una sola vez a los 30 s', () {
    fakeAsync((async) {
      repo = RepoToken(alerta: alertaPrueba(), guardia: guardiaPrueba(), fallos: [_espera30]);
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, hasLength(1));

      async.elapse(const Duration(seconds: 29));
      expect(repo.tokensRegistrados, hasLength(1), reason: 'antes del Retry-After no se reintenta');

      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, hasLength(2), reason: 'un solo reintento a los 30 s');

      async.elapse(const Duration(seconds: 90));
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, hasLength(2), reason: 'no entra en bucle');

      registro.dispose();
      push.cerrar();
    });
  });

  test('(a) si la sesión se cierra a los 10 s no hay reintento y se borra el token local', () {
    fakeAsync((async) {
      repo = RepoToken(alerta: alertaPrueba(), guardia: guardiaPrueba(), fallos: [_espera30]);
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, hasLength(1));

      async.elapse(const Duration(seconds: 10));
      sesion.cerrarSesion();
      async.flushMicrotasks();
      expect(push.borrados, 1, reason: 'al cerrar sesión se borra el token del teléfono');

      async.elapse(const Duration(seconds: 21));
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, hasLength(1), reason: 'sin sesión no se habla con el servidor');

      registro.dispose();
      push.cerrar();
    });
  });

  test('(b) si entra otro guardia a los 10 s, su registro reemplaza al reintento', () {
    fakeAsync((async) {
      repo = RepoToken(alerta: alertaPrueba(), guardia: guardiaPrueba(), fallos: [_espera30]);
      final auth = AuthEspia(usuarioActual: usuarioConId('u-1'));
      final sesion = sesionDe(auth);
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, hasLength(1));

      // El guardia u-1 cierra sesión y u-2 entra en el mismo teléfono.
      async.elapse(const Duration(seconds: 10));
      sesion.cerrarSesion();
      async.flushMicrotasks();
      // El cierre borra el token local; al entrar otra persona, el teléfono pide uno nuevo.
      push.token = 'token-2';
      auth.usuarioActual = usuarioConId('u-2');
      sesion.refrescar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1', 'token-2'], reason: 'el login nuevo se registra en el acto');

      async.elapse(const Duration(seconds: 21));
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1', 'token-2'], reason: 'el reintento viejo no se manda');

      registro.dispose();
      push.cerrar();
    });
  });

  test('(d) un TOO_MANY_REQUESTS sin reintentarEn espera 60 s', () {
    fakeAsync((async) {
      repo = RepoToken(alerta: alertaPrueba(), guardia: guardiaPrueba(), fallos: [_demasiadas]);
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, hasLength(1));

      async.elapse(const Duration(seconds: 30));
      expect(repo.tokensRegistrados, hasLength(1), reason: 'el valor por defecto es 60 s');

      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, hasLength(2));

      registro.dispose();
      push.cerrar();
    });
  });

  test('al cerrar sesión se borra el token local aunque el logout del servidor falle (criterio 5)', () {
    fakeAsync((async) {
      final auth = AuthLogoutQueFalla(usuarioActual: usuarioConId('u-1'));
      final sesion = sesionDe(auth);
      final registro = RegistroDispositivo(push: push, alertas: repo, sesion: sesion);

      registro.iniciar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1']);

      Object? error;
      unawaited(
        sesion.cerrarSesion().catchError((Object e) {
          error = e;
          return null;
        }),
      );
      async.flushMicrotasks();

      expect(error, isA<ServicioNoDisponibleError>());
      expect(push.borrados, 1);
      expect(push.token, isNull);

      registro.dispose();
      push.cerrar();
    });
  });

  test('6b: si antesDeRegistrar lanza, el PUT se hace igual y una sola vez', () {
    fakeAsync((async) {
      var pedidos = 0;
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(
        push: push,
        alertas: repo,
        sesion: sesion,
        antesDeRegistrar: () async {
          pedidos++;
          throw StateError('permiso');
        },
      );

      registro.iniciar();
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1']);

      // El permiso se pide una sola vez por sesión, aunque el token rote.
      push.emitirToken('token-2');
      async.flushMicrotasks();
      expect(repo.tokensRegistrados, ['token-1', 'token-2']);
      expect(pedidos, 1);

      registro.dispose();
      push.cerrar();
    });
  });

  test('6b: si el permiso queda negado, el PUT se hace igual', () {
    fakeAsync((async) {
      var pedidos = 0;
      final sesion = sesionDe(AuthEspia(usuarioActual: usuarioConId('u-1')));
      final registro = RegistroDispositivo(
        push: push,
        alertas: repo,
        sesion: sesion,
        antesDeRegistrar: () async => pedidos++,
      );

      registro.iniciar();
      async.flushMicrotasks();

      expect(repo.tokensRegistrados, ['token-1']);
      expect(pedidos, 1);

      registro.dispose();
      push.cerrar();
    });
  });
}
