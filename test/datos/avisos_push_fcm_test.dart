// Arranque sin configuración de Firebase (LOGIC-01, criterio 8): el push queda apagado y el
// único log no lleva token ni el contenido de `data`.
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/datos/avisos_push_fcm.dart';

void main() {
  test('sin Firebase el arranque se apaga y el log no lleva el token', () async {
    final logs = <String>[];
    final anterior = debugPrint;
    debugPrint = (String? mensaje, {int? wrapWidth}) => logs.add(mensaje ?? '');
    try {
      final push = await AvisosPushFcm.crear();
      expect(push.disponible, isFalse);
      expect(await push.obtenerToken(), isNull);
    } finally {
      debugPrint = anterior;
    }

    expect(logs.where((linea) => linea.contains('push apagado')), hasLength(1));
    expect(logs.join('\n'), isNot(contains('token')));
  });
}
