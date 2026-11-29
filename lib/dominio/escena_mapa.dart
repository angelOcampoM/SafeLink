// CAPA: DOMINIO — escena del mapa (G-04, G-06)
// Qué puntos se dibujan y dónde: el usuario, el guardia, su rumbo y el radio de la geocerca.
// Dart puro e inmutable: UI-01 decide cómo se ve y LOGIC-04 agregará la ruta.
// No hace: no dibuja, no calcula distancias ni rutas y no decide colores.

import 'punto_geo.dart';
import 'regla_geocerca.dart';

enum TipoPuntoMapa { guardia, usuario }

/// Un punto de la escena. El rumbo se guarda normalizado en `0..359`.
class PuntoMapa {
  PuntoMapa({
    required this.posicion,
    required this.tipo,
    int? rumbo,
  }) : rumbo = rumbo == null ? null : ReglaGeocerca.normalizarRumbo(rumbo);

  final PuntoGeo posicion;
  final TipoPuntoMapa tipo;
  final int? rumbo;

  @override
  bool operator ==(Object other) =>
      other is PuntoMapa && other.posicion == posicion && other.tipo == tipo && other.rumbo == rumbo;

  @override
  int get hashCode => Object.hash(posicion, tipo, rumbo);

  @override
  String toString() => 'PuntoMapa(${tipo.name}, $posicion, rumbo: $rumbo)';
}

/// Lo que el mapa debe mostrar. Un punto cuya ubicación no se conoce no se inventa: se omite
/// y su bandera queda activa. El usuario siempre va antes que el guardia.
class EscenaMapa {
  EscenaMapa({
    List<PuntoMapa> puntos = const [],
    this.radioGeocercaMetros,
    this.faltaUbicacionUsuario = false,
    this.faltaUbicacionGuardia = false,
  }) : puntos = List.unmodifiable([
          ...puntos.where((p) => p.tipo == TipoPuntoMapa.usuario),
          ...puntos.where((p) => p.tipo == TipoPuntoMapa.guardia),
        ]);

  final List<PuntoMapa> puntos;

  /// Radio de la geocerca, centrado en el punto del usuario.
  final int? radioGeocercaMetros;
  final bool faltaUbicacionUsuario;
  final bool faltaUbicacionGuardia;

  /// El usuario si existe; si no, el guardia; si no hay puntos, `null`.
  PuntoGeo? get centro => vacia ? null : puntos.first.posicion;

  bool get vacia => puntos.isEmpty;

  @override
  bool operator ==(Object other) {
    if (other is! EscenaMapa) return false;
    if (other.radioGeocercaMetros != radioGeocercaMetros ||
        other.faltaUbicacionUsuario != faltaUbicacionUsuario ||
        other.faltaUbicacionGuardia != faltaUbicacionGuardia ||
        other.puntos.length != puntos.length) {
      return false;
    }
    for (var i = 0; i < puntos.length; i++) {
      if (puntos[i] != other.puntos[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(radioGeocercaMetros, faltaUbicacionUsuario, faltaUbicacionGuardia, Object.hashAll(puntos));
}
