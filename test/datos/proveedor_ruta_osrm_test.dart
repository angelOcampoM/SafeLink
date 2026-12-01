// G-06: el proveedor de rutas nunca lanza; OSRM vuelve a la línea recta ante cualquier fallo.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safelink/datos/proveedor_ruta.dart';
import 'package:safelink/datos/proveedor_ruta_osrm.dart';
import 'package:safelink/dominio/dominio.dart';

void main() {
  const origen = PuntoGeo(18.84, -99.18);
  const destino = PuntoGeo(18.85, -99.17);

  ProveedorRutaOsrm osrm(
    Future<http.Response> Function(http.Request) manejador, {
    Duration limite = const Duration(seconds: 5),
  }) =>
      ProveedorRutaOsrm(
        base: Uri.parse('https://osrm.example.com'),
        cliente: MockClient(manejador),
        limite: limite,
      );

  http.Response ok(List<List<double>> coordenadas) => http.Response(
        jsonEncode({
          'code': 'Ok',
          'routes': [
            {
              'geometry': {'coordinates': coordenadas},
            },
          ],
        }),
        200,
      );

  group('contrato y línea recta', () {
    test('RutaLineaRecta no usa red y devuelve los dos extremos', () async {
      const proveedor = RutaLineaRecta();

      final ruta = await proveedor.calcular(origen, destino);

      expect(proveedor.usaRed, isFalse);
      expect(ruta.fuente, FuenteRuta.lineaRecta);
      expect(ruta.puntos, [origen, destino]);
    });

    test('ProveedorRutaSimulado cuenta las llamadas y responde cuando se le pide', () async {
      final proveedor = ProveedorRutaSimulado(usaRed: true, automatico: false);

      final pendiente = proveedor.calcular(origen, destino);
      expect(proveedor.llamadas, 1);
      expect(proveedor.pendientes, 1);
      proveedor.responderConCalles();

      final ruta = await pendiente;

      expect(ruta.fuente, FuenteRuta.calles);
      expect(ruta.puntos, [origen, destino]);
    });
  });

  group('ProveedorRutaOsrm', () {
    test('usa la URL de OSRM en orden lng,lat y devuelve la geometría en lat,lng', () async {
      late http.Request peticion;
      final proveedor = osrm((r) async {
        peticion = r;
        return ok([
          [-99.18, 18.84],
          [-99.175, 18.845],
          [-99.17, 18.85],
        ]);
      });

      final ruta = await proveedor.calcular(origen, destino);

      expect(
        peticion.url.toString(),
        'https://osrm.example.com/route/v1/driving/-99.18,18.84;-99.17,18.85?overview=full&geometries=geojson',
      );
      expect(ruta.fuente, FuenteRuta.calles);
      expect(ruta.puntos, [
        const PuntoGeo(18.84, -99.18),
        const PuntoGeo(18.845, -99.175),
        const PuntoGeo(18.85, -99.17),
      ]);
      expect(proveedor.usaRed, isTrue);
    });

    test('un 500 vuelve a la línea recta', () async {
      final proveedor = osrm((_) async => http.Response('error', 500));

      final ruta = await proveedor.calcular(origen, destino);

      expect(ruta.fuente, FuenteRuta.lineaRecta);
      expect(ruta.puntos, [origen, destino]);
    });

    test('un JSON inválido vuelve a la línea recta', () async {
      final proveedor = osrm((_) async => http.Response('{no es json', 200));

      final ruta = await proveedor.calcular(origen, destino);

      expect(ruta.fuente, FuenteRuta.lineaRecta);
    });

    test('code distinto de Ok vuelve a la línea recta', () async {
      final proveedor = osrm((_) async => http.Response(jsonEncode({'code': 'NoRoute', 'routes': []}), 200));

      final ruta = await proveedor.calcular(origen, destino);

      expect(ruta.fuente, FuenteRuta.lineaRecta);
    });

    test('una geometría vacía vuelve a la línea recta', () async {
      final proveedor = osrm((_) async => ok(const []));

      final ruta = await proveedor.calcular(origen, destino);

      expect(ruta.fuente, FuenteRuta.lineaRecta);
    });

    test('el tiempo agotado vuelve a la línea recta', () async {
      final proveedor = osrm(
        (_) => Completer<http.Response>().future,
        limite: const Duration(milliseconds: 10),
      );

      final ruta = await proveedor.calcular(origen, destino);

      expect(ruta.fuente, FuenteRuta.lineaRecta);
      expect(ruta.puntos, [origen, destino]);
    });

    test('no imprime coordenadas ni la URL', () async {
      final impresiones = <String>[];
      await runZoned(
        () async {
          final proveedor = osrm(
            (_) async => ok([
              [-99.18, 18.84],
              [-99.17, 18.85],
            ]),
          );
          await proveedor.calcular(origen, destino);
        },
        zoneSpecification: ZoneSpecification(
          print: (_, __, ___, linea) => impresiones.add(linea),
        ),
      );

      expect(impresiones, isEmpty);
    });
  });
}
