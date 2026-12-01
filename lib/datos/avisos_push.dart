// CAPA: DATOS — el contrato del push del guardia (G-02)
// G-02 Recepción: token del dispositivo, avisos en primer plano, toques y apertura en frío.
// Dice "avísame de esta alerta", no con qué servicio: en el teléfono es FCM
// (avisos_push_fcm.dart) y en web, escritorio y pruebas, la versión apagada de aquí abajo.
// No hace: no muestra notificaciones (eso es notificaciones_alerta.dart) ni navega.

import 'dart:async';

import '../dominio/aviso_alerta.dart';

abstract interface class AvisosPush {
  /// `false` en la versión apagada: sin configuración de Firebase o fuera de Android.
  bool get disponible;

  /// Token de FCM, o `null` si no hay push o si falló.
  Future<String?> obtenerToken();

  /// Emite cuando FCM rota el token.
  Stream<String> get tokensNuevos;

  /// Mensajes recibidos con la app visible.
  Stream<AvisoAlerta> get avisosEnPrimerPlano;

  /// Cierres recibidos con la app visible (DEC-10, C-L01-1).
  Stream<CierreAviso> get cierresEnPrimerPlano;

  /// El guardia tocó un aviso con la app viva.
  Stream<AvisoAlerta> get avisosAbiertos;

  /// El aviso que abrió la app en frío.
  Future<AvisoAlerta?> avisoQueAbrioLaApp();

  /// Borra el token del teléfono (al cerrar sesión). No llama al servidor.
  Future<void> borrarTokenLocal();
}

/// Sin push: streams vacíos y ningún token. Es la que corre en web, escritorio y pruebas.
class AvisosPushApagados implements AvisosPush {
  const AvisosPushApagados();

  @override
  bool get disponible => false;

  @override
  Future<String?> obtenerToken() async => null;

  @override
  Stream<String> get tokensNuevos => const Stream.empty();

  @override
  Stream<AvisoAlerta> get avisosEnPrimerPlano => const Stream.empty();

  @override
  Stream<CierreAviso> get cierresEnPrimerPlano => const Stream.empty();

  @override
  Stream<AvisoAlerta> get avisosAbiertos => const Stream.empty();

  @override
  Future<AvisoAlerta?> avisoQueAbrioLaApp() async => null;

  @override
  Future<void> borrarTokenLocal() async {}
}

/// Doble de pruebas: emite a mano y guarda lo que le pidieron.
class AvisosPushSimulados implements AvisosPush {
  AvisosPushSimulados({
    this.disponible = true,
    this.token = 'token-simulado',
    this.avisoInicial,
  });

  @override
  final bool disponible;

  /// Lo que devuelve [obtenerToken].
  String? token;

  /// Lo que devuelve [avisoQueAbrioLaApp].
  AvisoAlerta? avisoInicial;

  /// Cuántas veces se pidió borrar el token local.
  int borrados = 0;

  final _tokens = StreamController<String>.broadcast();
  final _primerPlano = StreamController<AvisoAlerta>.broadcast();
  final _cierres = StreamController<CierreAviso>.broadcast();
  final _abiertos = StreamController<AvisoAlerta>.broadcast();

  void emitirToken(String nuevo) => _tokens.add(nuevo);

  void emitirEnPrimerPlano(AvisoAlerta aviso) => _primerPlano.add(aviso);

  void emitirCierre(CierreAviso cierre) => _cierres.add(cierre);

  void emitirAbierto(AvisoAlerta aviso) => _abiertos.add(aviso);

  @override
  Future<String?> obtenerToken() async => disponible ? token : null;

  @override
  Stream<String> get tokensNuevos => _tokens.stream;

  @override
  Stream<AvisoAlerta> get avisosEnPrimerPlano => _primerPlano.stream;

  @override
  Stream<CierreAviso> get cierresEnPrimerPlano => _cierres.stream;

  @override
  Stream<AvisoAlerta> get avisosAbiertos => _abiertos.stream;

  @override
  Future<AvisoAlerta?> avisoQueAbrioLaApp() async => avisoInicial;

  @override
  Future<void> borrarTokenLocal() async {
    borrados++;
    token = null;
  }

  Future<void> cerrar() async {
    await _tokens.close();
    await _primerPlano.close();
    await _cierres.close();
    await _abiertos.close();
  }
}
