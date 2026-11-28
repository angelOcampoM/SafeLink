// CAPA: PRESENTACIÓN — registro del token del dispositivo del guardia (G-02 · D56)
// Vive con la sesión, igual que SeguimientoGuardia: no pertenece a una pantalla.
// Registra el token al entrar como guardia, al restaurar la sesión y cuando FCM lo rota;
// lo borra del teléfono al cerrar sesión. El servidor ya borra sus tokens en el logout (D42).
// No importa material.dart, no pinta y no decide el contenido de la notificación.

import 'dart:async';

import '../../datos/alerta_guardia_repository.dart';
import '../../datos/avisos_push.dart';
import '../../dominio/enums.dart';
import '../../dominio/errores.dart';
import '../sesion/sesion_view_model.dart';

class RegistroDispositivo {
  RegistroDispositivo({
    required AvisosPush push,
    required AlertaGuardiaRepository alertas,
    required SesionViewModel sesion,
    this.antesDeRegistrar,
  })  : _push = push,
        _alertas = alertas,
        _sesion = sesion;

  final AvisosPush _push;
  final AlertaGuardiaRepository _alertas;
  final SesionViewModel _sesion;

  /// Punto de enganche para pedir los permisos del sistema (DEC-06). LOGIC-02 lo conecta.
  /// Se ejecuta una sola vez por sesión de guardia.
  final Future<void> Function()? antesDeRegistrar;

  /// Espera por defecto de un `429` sin `Retry-After` (C-L01-3b).
  static const _esperaPorDefecto = Duration(seconds: 60);

  StreamSubscription<String>? _subTokens;

  /// Sesión de guardia para la que ya se registró (o se está registrando) el token.
  String? _registradoPara;
  bool _habiaSesion = false;
  bool _permisosPedidos = false;
  bool _enVuelo = false;

  /// Último token que llegó mientras había un envío en vuelo: gana el más reciente.
  String? _pendiente;
  bool _hayPendiente = false;

  /// Espera del único reintento por `429`. Se puede cancelar (reglas 4 y 7).
  Timer? _temporizadorReintento;
  Completer<bool>? _reintento;

  void iniciar() {
    _sesion.removeListener(_alCambiarLaSesion);
    _sesion.addListener(_alCambiarLaSesion);
    _subTokens?.cancel();
    _subTokens = _push.tokensNuevos.listen(_alRotarToken);
    _alCambiarLaSesion();
  }

  void _alCambiarLaSesion() {
    final usuario = _sesion.usuario;

    if (usuario == null) {
      // Regla 6: sin sesión no se habla con el servidor; el logout ya borró sus tokens.
      if (_habiaSesion) {
        _habiaSesion = false;
        _registradoPara = null;
        _permisosPedidos = false;
        _pendiente = null;
        _hayPendiente = false;
        _cancelarReintento();
        unawaited(_push.borrarTokenLocal());
      }
      return;
    }

    _habiaSesion = true;
    // Regla 1: solo el guardia y solo si hay push configurado.
    if (usuario.rol != RolUsuario.guardia || !_push.disponible) return;
    // Regla 2: un refresh de la sesión no cuenta; el mismo usuario ya quedó registrado.
    if (_registradoPara == usuario.id) return;
    _registradoPara = usuario.id;
    unawaited(_registrarAhora());
  }

  void _alRotarToken(String token) {
    if (_sesion.usuario?.rol != RolUsuario.guardia || !_push.disponible) return;
    unawaited(_registrar(token));
  }

  Future<void> _registrarAhora() async {
    final token = await _push.obtenerToken();
    if (token == null || token.isEmpty) return;
    await _registrar(token);
  }

  /// Regla 7: un solo registro en vuelo; si llega otro token, se manda el más reciente.
  Future<void> _registrar(String token) async {
    if (_enVuelo) {
      _pendiente = token;
      _hayPendiente = true;
      // Regla 4/7: un registro nuevo (otro login o un token nuevo) reemplaza al reintento.
      _cancelarReintento();
      return;
    }
    _enVuelo = true;
    try {
      var siguiente = token;
      while (true) {
        _hayPendiente = false;
        await _enviar(siguiente);
        if (!_hayPendiente || _pendiente == null) return;
        siguiente = _pendiente!;
      }
    } finally {
      _enVuelo = false;
    }
  }

  Future<void> _enviar(String token) async {
    // C2 (DEC-10): si el reintento por 429 llega cuando la sesión ya cambió de usuario, el
    // token es de la sesión anterior y no se manda.
    final usuarioId = _sesion.usuario?.id;
    if (!_permisosPedidos) {
      _permisosPedidos = true;
      try {
        await antesDeRegistrar?.call();
      } on Object {
        // Que el permiso falle no impide registrar el token.
      }
    }
    try {
      await _alertas.registrarDispositivo(token);
    } on SinSesionError {
      // Regla 3: la sesión ya lleva al login; no se reintenta.
      return;
    } on ErrorDominio catch (e) {
      if (e.codigo == 'UNAUTHORIZED') return;
      if (e.codigo == 'TOO_MANY_REQUESTS') {
        // Regla 4: como mucho un reintento, después de lo que pida `Retry-After` (C-L01-3b).
        // Un `ErrorDominio` genérico con ese código usa el valor por defecto de 60 s.
        final espera = e is DemasiadasPeticionesError ? e.reintentarEn : _esperaPorDefecto;
        // Si durante la espera hubo otro registro o se cerró la sesión, el reintento se cancela.
        if (!await _esperarReintento(espera)) return;
        // Antes de reenviar, la sesión tiene que seguir siendo del mismo guardia.
        final actual = _sesion.usuario;
        if (actual == null || actual.id != usuarioId || actual.rol != RolUsuario.guardia) return;
        try {
          await _alertas.registrarDispositivo(token);
        } on Object {
          // Si el reintento también falla, el siguiente evento lo vuelve a intentar.
        }
      }
      // Regla 5: 400, 403 o red no se reintentan en bucle.
    } on Object {
      // Error de red: el siguiente evento (login, token o abrir la app) lo vuelve a intentar.
    }
  }

  /// Espera el reintento del `429`. Devuelve `false` si otro registro o el cierre de sesión la
  /// cancelaron (reglas 4 y 7).
  Future<bool> _esperarReintento(Duration espera) async {
    final aviso = Completer<bool>();
    _reintento = aviso;
    _temporizadorReintento = Timer(espera, () {
      if (!aviso.isCompleted) aviso.complete(true);
    });
    final completo = await aviso.future;
    _temporizadorReintento?.cancel();
    _temporizadorReintento = null;
    _reintento = null;
    return completo;
  }

  /// Cancela la espera en curso, si hay: la reemplaza un registro nuevo o el fin de la sesión.
  void _cancelarReintento() {
    final aviso = _reintento;
    if (aviso != null && !aviso.isCompleted) aviso.complete(false);
  }

  void dispose() {
    _sesion.removeListener(_alCambiarLaSesion);
    _subTokens?.cancel();
    _subTokens = null;
    _cancelarReintento();
  }
}
