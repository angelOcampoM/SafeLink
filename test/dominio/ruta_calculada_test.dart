// G-06: la ruta es el camino entre el guardia y el usuario; por defecto, línea recta.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/dominio/dominio.dart';

void main() {
  const guardia = PuntoGeo(18.8410, -99.1800);
  const usuario = PuntoGeo(18.8400, -99.1800);

  test('la línea recta va del guardia al usuario y no guarda distancia ni tiempo', () {
    final ruta = RutaCalculada.lineaRecta(guardia, usuario);

    expect(ruta.fuente, FuenteRuta.lineaRecta);
    expect(ruta.puntos, [guardia, usuario]);
    expect(ruta.origen, guardia);
    expect(ruta.destino, usuario);
  });

  test('una ruta por calles conserva todos sus puntos', () {
    const medio = PuntoGeo(18.8405, -99.1795);
    final ruta = RutaCalculada(puntos: [guardia, medio, usuario], fuente: FuenteRuta.calles);

    expect(ruta.fuente, FuenteRuta.calles);
    expect(ruta.puntos, [guardia, medio, usuario]);
    expect(ruta.origen, guardia);
    expect(ruta.destino, usuario);
  });

  test('una ruta necesita al menos dos puntos', () {
    expect(
      () => RutaCalculada(puntos: [guardia], fuente: FuenteRuta.lineaRecta),
      throwsA(isA<AssertionError>()),
    );
  });

  test('dos rutas con los mismos puntos y fuente son iguales', () {
    final a = RutaCalculada.lineaRecta(guardia, usuario);
    final b = RutaCalculada.lineaRecta(guardia, usuario);

    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('cambiar la fuente o un punto hace distintas a las rutas', () {
    final recta = RutaCalculada.lineaRecta(guardia, usuario);
    final calles = RutaCalculada(puntos: [guardia, usuario], fuente: FuenteRuta.calles);
    final otra = RutaCalculada.lineaRecta(guardia, const PuntoGeo(18.8500, -99.1800));

    expect(recta, isNot(calles));
    expect(recta, isNot(otra));
  });
}
