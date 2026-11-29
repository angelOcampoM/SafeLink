// CAPA: DATOS — estado del bloqueo de pantalla y ajustes del sistema (G-02 · R1 · R3 · DEC-11)
// Pregunta al sistema si el teléfono está bloqueado, pide desbloquearlo y muestra u oculta
// la ventana sobre el bloqueo. También lee la exención de ahorro de batería y la pantalla
// completa. En el teléfono habla por el canal `safelink/avisos`; en web, escritorio y pruebas
// hay versiones apagada y simulada.
// No hace: no decide cuándo mostrarse (eso es AlarmaBloqueo) ni pinta.

import 'package:flutter/services.dart';

/// Contrato de lo que se puede preguntar y pedir al sistema sobre el bloqueo.
abstract interface class PantallaBloqueo {
  Future<bool> pantallaBloqueada();
  Future<bool> desbloquear();
  Future<void> mostrarSobreBloqueo();
  Future<void> soltarSobreBloqueo();
  Future<bool> exentaDeAhorroBateria();
  Future<void> abrirAjustesBateria();

  /// `null` en Android anterior a 14: ahí el permiso se concede al instalar (D57).
  Future<bool?> puedeUsarPantallaCompleta();
  Future<void> abrirAjustesPantallaCompleta();
}

/// Implementación real: un solo canal con MainActivity.
class PantallaBloqueoCanal implements PantallaBloqueo {
  PantallaBloqueoCanal({MethodChannel? canal}) : _canal = canal ?? const MethodChannel('safelink/avisos');

  final MethodChannel _canal;

  @override
  Future<bool> pantallaBloqueada() async => await _canal.invokeMethod<bool>('pantallaBloqueada') ?? false;

  @override
  Future<bool> desbloquear() async => await _canal.invokeMethod<bool>('desbloquear') ?? false;

  @override
  Future<void> mostrarSobreBloqueo() async => _canal.invokeMethod<void>('mostrarSobreBloqueo');

  @override
  Future<void> soltarSobreBloqueo() async => _canal.invokeMethod<void>('soltarSobreBloqueo');

  @override
  Future<bool> exentaDeAhorroBateria() async =>
      await _canal.invokeMethod<bool>('exentaDeAhorroBateria') ?? false;

  @override
  Future<void> abrirAjustesBateria() async => _canal.invokeMethod<void>('abrirAjustesBateria');

  @override
  Future<bool?> puedeUsarPantallaCompleta() async =>
      await _canal.invokeMethod<bool>('puedeUsarPantallaCompleta');

  @override
  Future<void> abrirAjustesPantallaCompleta() async =>
      _canal.invokeMethod<void>('abrirAjustesPantallaCompleta');
}

/// Web, escritorio y pruebas: nunca bloqueada y todo concedido.
class PantallaBloqueoApagada implements PantallaBloqueo {
  const PantallaBloqueoApagada();

  @override
  Future<bool> pantallaBloqueada() async => false;

  @override
  Future<bool> desbloquear() async => true;

  @override
  Future<void> mostrarSobreBloqueo() async {}

  @override
  Future<void> soltarSobreBloqueo() async {}

  @override
  Future<bool> exentaDeAhorroBateria() async => true;

  @override
  Future<void> abrirAjustesBateria() async {}

  @override
  Future<bool?> puedeUsarPantallaCompleta() async => true;

  @override
  Future<void> abrirAjustesPantallaCompleta() async {}
}

/// Doble de pruebas: fija el estado y registra las llamadas en orden.
class PantallaBloqueoSimulada implements PantallaBloqueo {
  PantallaBloqueoSimulada({
    this.bloqueada = false,
    this.resultadoDesbloquear = true,
    this.exenta = true,
    this.pantallaCompleta = true,
  });

  bool bloqueada;
  bool resultadoDesbloquear;
  bool exenta;

  /// `null` simula Android anterior a 14 (no aplica).
  bool? pantallaCompleta;

  /// Nombres de las llamadas, en el orden en que ocurrieron.
  final llamadas = <String>[];

  @override
  Future<bool> pantallaBloqueada() async {
    llamadas.add('pantallaBloqueada');
    return bloqueada;
  }

  @override
  Future<bool> desbloquear() async {
    llamadas.add('desbloquear');
    return resultadoDesbloquear;
  }

  @override
  Future<void> mostrarSobreBloqueo() async => llamadas.add('mostrarSobreBloqueo');

  @override
  Future<void> soltarSobreBloqueo() async => llamadas.add('soltarSobreBloqueo');

  @override
  Future<bool> exentaDeAhorroBateria() async {
    llamadas.add('exentaDeAhorroBateria');
    return exenta;
  }

  @override
  Future<void> abrirAjustesBateria() async => llamadas.add('abrirAjustesBateria');

  @override
  Future<bool?> puedeUsarPantallaCompleta() async {
    llamadas.add('puedeUsarPantallaCompleta');
    return pantallaCompleta;
  }

  @override
  Future<void> abrirAjustesPantallaCompleta() async => llamadas.add('abrirAjustesPantallaCompleta');
}
