// CAPA: DATOS — adaptador OSRM para la ruta por calles (G-06)
// Pide la geometría a un servidor OSRM solo si main.dart lo configura con
// RUTA_OSRM_URL. Ante cualquier fallo devuelve la línea recta y nunca lanza.
// No hace: no registra coordenadas ni la URL completa, ni elige el proveedor.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../dominio/punto_geo.dart';
import '../dominio/ruta_calculada.dart';
import 'proveedor_ruta.dart';

class ProveedorRutaOsrm implements ProveedorRuta {
  ProveedorRutaOsrm({
    required this.base,
    http.Client? cliente,
    this.limite = const Duration(seconds: 5),
  })  : _cliente = cliente ?? http.Client(),
        assert(base.isScheme('https'), 'OSRM debe usar https');

  final Uri base;
  final http.Client _cliente;

  /// Tiempo máximo de espera antes de volver a la línea recta.
  final Duration limite;

  @override
  bool get usaRed => true;

  @override
  Future<RutaCalculada> calcular(PuntoGeo origen, PuntoGeo destino) async {
    final lineaRecta = RutaCalculada.lineaRecta(origen, destino);
    if (!base.isScheme('https')) return lineaRecta;
    try {
      final respuesta = await _cliente.get(_url(origen, destino)).timeout(limite);
      if (respuesta.statusCode != 200) return lineaRecta;
      final json = jsonDecode(respuesta.body);
      if (json is! Map || json['code'] != 'Ok') return lineaRecta;
      final routes = json['routes'];
      if (routes is! List || routes.isEmpty) return lineaRecta;
      final ruta = routes.first;
      if (ruta is! Map) return lineaRecta;
      final geometria = ruta['geometry'];
      if (geometria is! Map) return lineaRecta;
      final coordenadas = geometria['coordinates'];
      if (coordenadas is! List || coordenadas.isEmpty) return lineaRecta;
      final puntos = <PuntoGeo>[];
      for (final coordenada in coordenadas) {
        if (coordenada is! List || coordenada.length < 2) return lineaRecta;
        final lng = coordenada[0];
        final lat = coordenada[1];
        if (lng is! num || lat is! num) return lineaRecta;
        puntos.add(PuntoGeo(lat.toDouble(), lng.toDouble()));
      }
      if (puntos.length < 2) return lineaRecta;
      return RutaCalculada(puntos: puntos, fuente: FuenteRuta.calles);
    } on Object {
      // Cualquier fallo (red, JSON, tiempo agotado) vuelve a la línea recta.
      return lineaRecta;
    }
  }

  /// OSRM devuelve la geometría en orden `[lng, lat]`; la petición usa ese orden.
  Uri _url(PuntoGeo origen, PuntoGeo destino) {
    final raiz = base.toString().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse(
      '$raiz/route/v1/driving/${origen.lng},${origen.lat};${destino.lng},${destino.lat}'
      '?overview=full&geometries=geojson',
    );
  }
}
