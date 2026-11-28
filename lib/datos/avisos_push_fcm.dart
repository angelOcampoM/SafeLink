// CAPA: DATOS — adaptador de Firebase Cloud Messaging (G-02 · D56)
// G-02 Criterio 1: con `google-services.json` y `PUSH_PROVIDER=fcm`, el guardia recibe el
// aviso con la app en primer plano, en segundo plano o cerrada.
// Arranque condicional (DEC-05): si Firebase no está configurado, se devuelve
// [AvisosPushApagados] y la app sigue por SSE. El log lleva solo el motivo, nunca el token ni
// el contenido de `data`.
// No hace: no muestra notificaciones (las muestra notificaciones_alerta) ni navega.

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../dominio/aviso_alerta.dart';
import 'avisos_push.dart';
import 'notificaciones_alerta.dart';

/// Manejador de segundo plano de FCM (C-L01-4).
///
/// Es de nivel superior y está anotado para que el motor lo encuentre desde el isolate que
/// Android despierta con la app cerrada. Inicia Firebase otra vez dentro de ese isolate.
@pragma('vm:entry-point')
Future<void> manejarAvisoEnSegundoPlano(RemoteMessage mensaje) async {
  try {
    await Firebase.initializeApp();
  } on Object {
    return; // sin configuración no hay nada que mostrar; no se registra el mensaje
  }
  await despacharAvisoDePush(mensaje.data);
}

class AvisosPushFcm implements AvisosPush {
  AvisosPushFcm._(this._mensajeria);

  final FirebaseMessaging _mensajeria;
  final _tokens = StreamController<String>.broadcast();
  final _primerPlano = StreamController<AvisoAlerta>.broadcast();
  final _cierres = StreamController<CierreAviso>.broadcast();
  final _abiertos = StreamController<AvisoAlerta>.broadcast();
  final _suscripciones = <StreamSubscription<Object?>>[];

  /// Arranca Firebase o devuelve la versión apagada si no hay configuración.
  static Future<AvisosPush> crear() async {
    try {
      await Firebase.initializeApp();
    } on Object {
      // Motivo fijo: nunca se imprime la excepción (puede traer rutas o datos del proyecto).
      debugPrint('SafeLink: push apagado (sin configuración de Firebase)');
      return const AvisosPushApagados();
    }
    final mensajeria = FirebaseMessaging.instance;
    // Antes de cualquier otra llamada de mensajería (C-L01-4).
    FirebaseMessaging.onBackgroundMessage(manejarAvisoEnSegundoPlano);
    return AvisosPushFcm._(mensajeria).._conectar();
  }

  void _conectar() {
    _suscripciones.add(
      FirebaseMessaging.onMessage.listen((mensaje) {
        despacharMensajeEnPrimerPlano(
          mensaje.data,
          alAviso: _primerPlano.add,
          alCierre: _cierres.add,
        );
      }),
    );
    _suscripciones.add(
      FirebaseMessaging.onMessageOpenedApp.listen((mensaje) {
        final aviso = AvisoAlerta.desdeDatos(mensaje.data);
        if (aviso != null) _abiertos.add(aviso);
      }),
    );
    _suscripciones.add(
      // ignore: deprecated_member_use — FCM con tokens sigue vigente; migración a FID en LOGIC-06 (D56)
      _mensajeria.onTokenRefresh.listen(_tokens.add),
    );
  }

  @override
  bool get disponible => true;

  @override
  Future<String?> obtenerToken() async {
    try {
      // ignore: deprecated_member_use — FCM con tokens sigue vigente; migración a FID en LOGIC-06 (D56)
      return await _mensajeria.getToken();
    } on Object {
      return null;
    }
  }

  @override
  Stream<String> get tokensNuevos => _tokens.stream;

  @override
  Stream<AvisoAlerta> get avisosEnPrimerPlano => _primerPlano.stream;

  @override
  Stream<CierreAviso> get cierresEnPrimerPlano => _cierres.stream;

  @override
  Stream<AvisoAlerta> get avisosAbiertos => _abiertos.stream;

  @override
  Future<AvisoAlerta?> avisoQueAbrioLaApp() async {
    try {
      final mensaje = await _mensajeria.getInitialMessage();
      return mensaje == null ? null : AvisoAlerta.desdeDatos(mensaje.data);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> borrarTokenLocal() async {
    try {
      // ignore: deprecated_member_use — FCM con tokens sigue vigente; migración a FID en LOGIC-06 (D56)
      await _mensajeria.deleteToken();
    } on Object {
      // Sin red o sin configuración: no hay nada que hacer, la sesión ya se cerró.
    }
  }
}
