// CAPA: PRESENTACIÓN — coordinador de avisos del guardia (G-02 · C-L02-5)
// Une push, notificaciones locales, sesión, apertura y alarma sobre el bloqueo. Vive con la
// sesión, igual que SeguimientoGuardia: no pertenece a una pantalla.
// No importa material.dart, no pinta y no navega: deja la apertura en AperturaPendiente.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../datos/avisos_push.dart';
import '../../datos/notificaciones_alerta.dart';
import '../../datos/pantalla_bloqueo.dart';
import '../../dominio/aviso_alerta.dart';
import '../../dominio/enums.dart';
import '../comun/rutas/app_routes.dart';
import '../comun/rutas/apertura_pendiente.dart';
import '../sesion/sesion_view_model.dart';
import 'alarma_bloqueo.dart';

/// Ids que ya se abrieron, para no duplicar el banner con la notificación (corrección 2).
class RegistroAvisosAbiertos extends ChangeNotifier {
  final _ids = <String>{};

  Iterable<String> get ids => _ids;
  bool fueAbierta(String id) => _ids.contains(id);

  /// Agrega el id y notifica solo si era nuevo.
  void marcar(String id) {
    if (!_ids.add(id)) return;
    notifyListeners();
  }

  void limpiar() {
    if (_ids.isEmpty) return;
    _ids.clear();
    notifyListeners();
  }
}

class CoordinadorAvisos {
  CoordinadorAvisos({
    required AvisosPush push,
    required NotificacionesAlerta notificaciones,
    required AperturaPendiente apertura,
    required SesionViewModel sesion,
    required RegistroAvisosAbiertos abiertos,
    required PantallaBloqueo bloqueo,
    required AlarmaBloqueo alarma,
    required ValueListenable<String> rutaActual,
  })  : _push = push,
        _notificaciones = notificaciones,
        _apertura = apertura,
        _sesion = sesion,
        _abiertos = abiertos,
        _bloqueo = bloqueo,
        _alarma = alarma,
        _rutaActual = rutaActual;

  final AvisosPush _push;
  final NotificacionesAlerta _notificaciones;
  final AperturaPendiente _apertura;
  final SesionViewModel _sesion;
  final RegistroAvisosAbiertos _abiertos;
  final PantallaBloqueo _bloqueo;
  final AlarmaBloqueo _alarma;
  final ValueListenable<String> _rutaActual;

  StreamSubscription<AvisoAlerta>? _subPrimerPlano;
  StreamSubscription<CierreAviso>? _subCierres;
  StreamSubscription<AvisoAlerta>? _subAbiertos;
  StreamSubscription<String>? _subTocadas;

  bool _iniciado = false;
  bool _habiaSesion = false;

  /// Se llama una sola vez, antes de `runApp` (R1).
  Future<void> iniciar() async {
    if (_iniciado) return;
    _iniciado = true;
    _suscribir();
    await _notificaciones.preparar();
    final aviso = await _push.avisoQueAbrioLaApp();
    final tocada = await _notificaciones.tocadaAlArrancar();
    final id = tocada ?? aviso?.alertaId;
    if (id != null) await _alApertura(id);
  }

  void _suscribir() {
    _subPrimerPlano = _push.avisosEnPrimerPlano.listen((aviso) => unawaited(_alAviso(aviso)));
    _subCierres = _push.cierresEnPrimerPlano.listen((cierre) => unawaited(_alCierre(cierre)));
    _subAbiertos = _push.avisosAbiertos.listen((aviso) => unawaited(_alApertura(aviso.alertaId)));
    _subTocadas = _notificaciones.tocadas.listen((id) => unawaited(_alApertura(id)));
    _habiaSesion = _sesion.usuario != null;
    _sesion.addListener(_alCambiarSesion);
  }

  /// Regla 2: todo toque o arranque por notificación pasa por aquí.
  Future<void> _alApertura(String alertaId) async {
    _abiertos.marcar(alertaId);
    try {
      if (await _bloqueo.pantallaBloqueada()) {
        _alarma.activar(alertaId);
      } else {
        _apertura.guardar(alertaId);
      }
    } on Object {
      // Si el canal de bloqueo falla, la apertura no se pierde.
      _apertura.guardar(alertaId);
    }
  }

  /// Regla 3: en primer plano solo se publica fuera del listado y de la alerta abierta.
  Future<void> _alAviso(AvisoAlerta aviso) async {
    final usuario = _sesion.usuario;
    if (usuario == null || usuario.rol != RolUsuario.guardia) return;
    if (_abiertos.fueAbierta(aviso.alertaId)) return;
    final ruta = _rutaActual.value;
    if (ruta == AppRoutes.guardAlerts) return;
    if (ruta == AppRoutes.guardAlertDetail(aviso.alertaId)) return;
    try {
      await _notificaciones.mostrar(aviso, pantallaCompleta: false);
    } on Object {
      // Un aviso que falla no puede tumbar el stream de FCM.
    }
  }

  /// Regla 5: un cierre retira la notificación y apaga la alarma si era la activa.
  Future<void> _alCierre(CierreAviso cierre) async {
    try {
      await _notificaciones.retirar(cierre.alertaId);
    } on Object {
      // El cierre no puede romper la app.
    }
    if (_alarma.alertaId == cierre.alertaId) await _alarma.desactivar();
  }

  void _alCambiarSesion() {
    final usuario = _sesion.usuario;
    if (usuario != null) {
      _habiaSesion = true;
      return;
    }
    if (!_habiaSesion) return;
    _habiaSesion = false;
    unawaited(_cerrarSesion());
  }

  /// Regla 4, en orden: soltar el bloqueo, retirar todas y limpiar la apertura.
  Future<void> _cerrarSesion() async {
    try {
      await _alarma.desactivar();
    } on Object {
      // R3: aunque falle, la sesión ya se cerró.
    }
    try {
      await _notificaciones.retirarTodas();
    } on Object {
      // Sin plugin no hay nada que retirar.
    }
    _apertura.limpiar();
    _abiertos.limpiar();
  }

  void dispose() {
    _subPrimerPlano?.cancel();
    _subCierres?.cancel();
    _subAbiertos?.cancel();
    _subTocadas?.cancel();
    _sesion.removeListener(_alCambiarSesion);
    _subPrimerPlano = null;
    _subCierres = null;
    _subAbiertos = null;
    _subTocadas = null;
  }
}

/// Arranque acotado a 3 s (auditoría C): nunca lanza y nunca deja la app sin arrancar.
Future<void> iniciarAvisosAlArrancar(
  CoordinadorAvisos coordinador, {
  Duration limite = const Duration(seconds: 3),
}) async {
  try {
    await coordinador.iniciar().timeout(limite);
  } on TimeoutException {
    debugPrint('SafeLink: los avisos no respondieron a tiempo; se arranca sin alarma');
  } on Object {
    debugPrint('SafeLink: los avisos no se pudieron iniciar; se arranca sin alarma');
  }
}
