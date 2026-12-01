// CAPA: PRESENTACIÓN — alarma sobre la pantalla de bloqueo (G-02 · C-L02-9 · R1 · R3)
// Guarda el id de la alerta que debe verse sin datos personales mientras el teléfono está
// bloqueado. La vista neutra la pinta UI-03; aquí solo se activa, se suelta el bloqueo en
// todas las salidas y se entrega la apertura cuando el guardia desbloquea.
// No hace: no muestra datos de la alerta, no navega y no pinta.

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../datos/pantalla_bloqueo.dart';
import '../comun/rutas/apertura_pendiente.dart';

class AlarmaBloqueo extends ChangeNotifier {
  AlarmaBloqueo({required PantallaBloqueo bloqueo, required AperturaPendiente apertura})
      : _bloqueo = bloqueo,
        _apertura = apertura;

  final PantallaBloqueo _bloqueo;
  final AperturaPendiente _apertura;

  String? _alertaId;

  /// Se vuelve `true` cuando la vista ya pidió mostrarse sobre el bloqueo. Evita repetir la
  /// llamada al cambiar de alerta y resuelve la carrera de dos activaciones en el mismo frame:
  /// cada una programa su callback y solo la que coincide con el id final muestra la ventana.
  bool _ventanaSolicitada = false;

  /// Solo el id: la vista neutra no lo muestra.
  String? get alertaId => _alertaId;
  bool get activa => _alertaId != null;

  /// Muestra la vista neutra y, después del primer frame, la ventana sobre el bloqueo.
  void activar(String id) {
    if (_alertaId == id) return;
    final yaSolicitada = _ventanaSolicitada;
    _alertaId = id;
    notifyListeners();
    // Con el teléfono bloqueado Flutter está en paused/hidden y no programa frames.
    SchedulerBinding.instance.scheduleForcedFrame();
    if (yaSolicitada) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!activa || _alertaId != id) return;
      _ventanaSolicitada = true;
      unawaited(_mostrarSobreBloqueo());
    });
  }

  /// El guardia tocó "Ver alerta": desbloquea y, si lo logra, abre el detalle.
  Future<void> verAlerta() async {
    final id = _alertaId;
    if (id == null) return;
    if (!await _bloqueo.desbloquear()) return;
    _apertura.guardar(id);
    await desactivar();
  }

  /// Si el guardia desbloqueó por su cuenta, la alarma ya no debe quedarse encima.
  Future<void> revisarAlVolver() async {
    final id = _alertaId;
    if (id == null) return;
    if (await _bloqueo.pantallaBloqueada()) return;
    _apertura.guardar(id);
    await desactivar();
  }

  /// R3: primero se suelta el bloqueo y después se apaga la vista neutra.
  Future<void> desactivar() async {
    _ventanaSolicitada = false;
    await _soltar();
    if (_alertaId == null) return;
    _alertaId = null;
    notifyListeners();
  }

  Future<void> _mostrarSobreBloqueo() async {
    try {
      await _bloqueo.mostrarSobreBloqueo();
    } on Object {
      // Un canal que falla no puede dejar la app atascada en la vista neutra.
    }
  }

  Future<void> _soltar() async {
    try {
      await _bloqueo.soltarSobreBloqueo();
    } on Object {
      // Soltar es idempotente: si el canal falla, la salida sigue.
    }
  }

  @override
  void dispose() {
    // Criterio 18e: se registra soltar antes de que `activa` pase a false.
    unawaited(_soltar());
    _ventanaSolicitada = false;
    _alertaId = null;
    super.dispose();
  }
}

/// Publica la alarma al árbol para que UI-03 pinte la vista neutra.
class AlarmaBloqueoScope extends InheritedNotifier<AlarmaBloqueo> {
  const AlarmaBloqueoScope({super.key, required AlarmaBloqueo alarma, required super.child})
      : super(notifier: alarma);

  static AlarmaBloqueo? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AlarmaBloqueoScope>()?.notifier;
}
