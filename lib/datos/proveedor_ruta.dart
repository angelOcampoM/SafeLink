// CAPA: DATOS — contrato de cálculo de rutas (G-06)
// El ViewModel pide una ruta entre el guardia y el usuario. La implementación por
// defecto es la línea recta, sin red; la de OSRM es opcional.
// No hace: no dibuja, no decide distancias ni tiempos y no elige el proveedor
// (eso es main.dart).

import 'dart:async';

import '../dominio/punto_geo.dart';
import '../dominio/ruta_calculada.dart';

abstract interface class ProveedorRuta {
  /// `true` cuando el cálculo sale a la red: el ViewModel espacia sus peticiones.
  bool get usaRed;

  /// Nunca lanza: si algo falla, devuelve `RutaCalculada.lineaRecta`.
  Future<RutaCalculada> calcular(PuntoGeo origen, PuntoGeo destino);
}

/// La ruta por defecto: une los dos puntos sin red y sin costo.
class RutaLineaRecta implements ProveedorRuta {
  const RutaLineaRecta();

  @override
  bool get usaRed => false;

  @override
  Future<RutaCalculada> calcular(PuntoGeo origen, PuntoGeo destino) async =>
      RutaCalculada.lineaRecta(origen, destino);
}

/// Doble de pruebas: cuenta las llamadas y permite responder cuando se decida.
class ProveedorRutaSimulado implements ProveedorRuta {
  ProveedorRutaSimulado({
    this.usaRed = false,
    this.fuente = FuenteRuta.calles,
    this.automatico = true,
  });

  @override
  final bool usaRed;

  /// Con qué fuente responde cuando [automatico] es `true`.
  final FuenteRuta fuente;

  /// Si es `false`, cada llamada queda pendiente hasta que la prueba la responda.
  final bool automatico;

  int llamadas = 0;
  final solicitudes = <({PuntoGeo origen, PuntoGeo destino})>[];

  final _pendientes = <({PuntoGeo origen, PuntoGeo destino, Completer<RutaCalculada> completer})>[];

  int get pendientes => _pendientes.length;

  @override
  Future<RutaCalculada> calcular(PuntoGeo origen, PuntoGeo destino) {
    llamadas++;
    solicitudes.add((origen: origen, destino: destino));
    if (automatico) {
      return Future.value(RutaCalculada(puntos: [origen, destino], fuente: fuente));
    }
    final completer = Completer<RutaCalculada>();
    _pendientes.add((origen: origen, destino: destino, completer: completer));
    return completer.future;
  }

  /// Completa el cálculo pendiente más antiguo con [ruta].
  void responder(RutaCalculada ruta) {
    _pendientes.removeAt(0).completer.complete(ruta);
  }

  void responderConLineaRecta() {
    final pendiente = _pendientes.removeAt(0);
    pendiente.completer.complete(RutaCalculada.lineaRecta(pendiente.origen, pendiente.destino));
  }

  void responderConCalles() {
    final pendiente = _pendientes.removeAt(0);
    pendiente.completer.complete(
      RutaCalculada(puntos: [pendiente.origen, pendiente.destino], fuente: FuenteRuta.calles),
    );
  }
}
