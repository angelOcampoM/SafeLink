// C-L01-3b · la capa de datos lee `Retry-After` de un 429 real (criterio 4c).
// Servidor de loopback de verdad: lo que se comprueba es la cabecera HTTP, no un doble del cliente.
// También cubre el PUT del token (C-L01-3) y la corrección F del acotado.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/almacen_tokens.dart';
import 'package:safelink/dominio/errores.dart';
import 'package:safelink/main.dart';

void main() {
  late HttpServer servidor;
  late List<String> recibidas;
  late List<String> cuerpos;
  late String? retryAfter;
  late int estado;
  late String cuerpo;

  setUp(() async {
    recibidas = [];
    cuerpos = [];
    retryAfter = null;
    estado = 429;
    cuerpo = '{"error":{"code":"TOO_MANY_REQUESTS","message":"Demasiados intentos."}}';
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servidor.listen((p) async {
      recibidas.add('${p.method} ${p.uri.path}');
      cuerpos.add(await utf8.decoder.bind(p).join());
      p.response.statusCode = estado;
      p.response.headers.contentType = ContentType.json;
      final cabecera = retryAfter;
      if (cabecera != null) p.response.headers.set('retry-after', cabecera);
      p.response.write(cuerpo);
      await p.response.close();
    });
  });

  tearDown(() async => servidor.close(force: true));

  Dependencias conApi() => Dependencias.crear(
        usarNube: true,
        urlApi: 'http://127.0.0.1:${servidor.port}/api/v1',
        almacenTokens: MemoriaAlmacenTokens(),
      );

  /// Llama al repositorio y devuelve la espera que trajo el error.
  Future<Duration> esperaCon(String? cabecera, {String? cuerpoPropio}) async {
    retryAfter = cabecera;
    if (cuerpoPropio != null) cuerpo = cuerpoPropio;
    try {
      await conApi().alertasGuardia.registrarDispositivo('token-de-prueba');
      fail('se esperaba DemasiadasPeticionesError');
    } on DemasiadasPeticionesError catch (e) {
      return e.reintentarEn;
    }
  }

  test('registrarDispositivo hace PUT /users/me/device-token con el token', () async {
    estado = 200;
    cuerpo = '{"data":null}';

    await conApi().alertasGuardia.registrarDispositivo('token-de-prueba');

    expect(recibidas, contains('PUT /api/v1/users/me/device-token'));
    expect(jsonDecode(cuerpos.single), {'token': 'token-de-prueba'});
  });

  test('el 429 usa la cabecera Retry-After; si falta o no se entiende, 60 s', () async {
    expect(await esperaCon('30'), const Duration(seconds: 30));
    expect(await esperaCon(null), const Duration(seconds: 60));
    expect(await esperaCon(''), const Duration(seconds: 60));
    expect(await esperaCon('abc'), const Duration(seconds: 60));
    expect(await esperaCon('-5'), const Duration(seconds: 60));
  });

  test('corrección F: 86400 s se acota a 300 s y 0 s a 1 s', () async {
    expect(await esperaCon('86400'), const Duration(seconds: 300));
    expect(await esperaCon('0'), const Duration(seconds: 1));
  });

  test('la cabecera manda sobre el retryAfterSeconds que traiga el cuerpo', () async {
    expect(
      await esperaCon(
        '30',
        cuerpoPropio: '{"error":{"code":"TOO_MANY_REQUESTS","message":"x","retryAfterSeconds":99}}',
      ),
      const Duration(seconds: 30),
    );
  });

  test('un 429 que no es el JSON del backend también conserva la espera', () async {
    expect(await esperaCon('30', cuerpoPropio: '<html>no</html>'), const Duration(seconds: 30));
    expect(await esperaCon('30', cuerpoPropio: '{"nada":true}'), const Duration(seconds: 30));
  });
}
