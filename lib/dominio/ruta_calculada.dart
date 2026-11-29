// CAPA: DOMINIO — ruta calculada (G-06)
// Los puntos que unen al guardia con el usuario y su origen: línea recta o calles.
// Dart puro: no calcula, no dibuja y no guarda distancia ni tiempo.
// No hace: no pide rutas (eso es datos/proveedor_ruta) ni decide el trazo (UI-01).

import 'punto_geo.dart';

enum FuenteRuta { lineaRecta, calles }

class RutaCalculada {
  RutaCalculada({
    required List<PuntoGeo> puntos,
    required this.fuente,
  })  : assert(puntos.length >= 2, 'Una ruta necesita al menos dos puntos'),
        puntos = List.unmodifiable(puntos);

  /// La ruta mínima: una línea recta entre los dos extremos.
  factory RutaCalculada.lineaRecta(PuntoGeo origen, PuntoGeo destino) =>
      RutaCalculada(puntos: [origen, destino], fuente: FuenteRuta.lineaRecta);

  final List<PuntoGeo> puntos;
  final FuenteRuta fuente;

  /// El primer punto es el guardia.
  PuntoGeo get origen => puntos.first;

  /// El último punto es el usuario.
  PuntoGeo get destino => puntos.last;

  @override
  bool operator ==(Object other) {
    if (other is! RutaCalculada || other.fuente != fuente || other.puntos.length != puntos.length) {
      return false;
    }
    for (var i = 0; i < puntos.length; i++) {
      if (puntos[i] != other.puntos[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(fuente, Object.hashAll(puntos));

  @override
  String toString() => 'RutaCalculada(${fuente.name}, ${puntos.length} puntos)';
}
