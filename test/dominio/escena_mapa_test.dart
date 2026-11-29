// G-04 · G-06: la escena del mapa describe puntos, rumbo y radio sin depender de Flutter.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/dominio/dominio.dart';

void main() {
  const usuario = PuntoGeo(18.8400, -99.1800);
  const guardia = PuntoGeo(18.8410, -99.1800);

  test('omite el punto sin ubicación y activa su bandera; nunca aparece (0,0)', () {
    final escena = EscenaMapa(
      puntos: [PuntoMapa(posicion: guardia, tipo: TipoPuntoMapa.guardia)],
      radioGeocercaMetros: 50,
      faltaUbicacionUsuario: true,
    );

    expect(escena.puntos, hasLength(1));
    expect(escena.puntos.single.tipo, TipoPuntoMapa.guardia);
    expect(escena.puntos.where((p) => p.posicion == const PuntoGeo(0, 0)), isEmpty);
    expect(escena.faltaUbicacionUsuario, isTrue);
    expect(escena.faltaUbicacionGuardia, isFalse);
    expect(escena.centro, guardia);
  });

  test('el usuario siempre se describe antes que el guardia', () {
    final escena = EscenaMapa(
      puntos: [
        PuntoMapa(posicion: guardia, tipo: TipoPuntoMapa.guardia),
        PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: 90),
      ],
    );

    expect(escena.puntos.map((p) => p.tipo), [TipoPuntoMapa.usuario, TipoPuntoMapa.guardia]);
    expect(escena.centro, usuario);
  });

  test('normaliza el rumbo a 0..359 y conserva null', () {
    expect(PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: 370).rumbo, 10);
    expect(PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: -10).rumbo, 350);
    expect(PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: 359).rumbo, 359);
    expect(PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario).rumbo, isNull);
  });

  test('sin puntos la escena está vacía y no tiene centro', () {
    final escena = EscenaMapa(faltaUbicacionUsuario: true, faltaUbicacionGuardia: true);

    expect(escena.vacia, isTrue);
    expect(escena.centro, isNull);
    expect(escena.puntos, isEmpty);
  });

  test('dos escenas con los mismos datos son iguales', () {
    final a = EscenaMapa(
      puntos: [
        PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: 45),
        PuntoMapa(posicion: guardia, tipo: TipoPuntoMapa.guardia),
      ],
      radioGeocercaMetros: 50,
    );
    final b = EscenaMapa(
      puntos: [
        PuntoMapa(posicion: guardia, tipo: TipoPuntoMapa.guardia),
        PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: 45),
      ],
      radioGeocercaMetros: 50,
    );

    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('la escena lleva la ruta entre el guardia y el usuario', () {
    final ruta = RutaCalculada.lineaRecta(guardia, usuario);
    final escena = EscenaMapa(
      puntos: [
        PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario),
        PuntoMapa(posicion: guardia, tipo: TipoPuntoMapa.guardia),
      ],
      ruta: ruta,
    );

    expect(escena.ruta, ruta);
  });

  test('la ruta forma parte de la igualdad de la escena', () {
    final puntos = [
      PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario),
      PuntoMapa(posicion: guardia, tipo: TipoPuntoMapa.guardia),
    ];

    expect(EscenaMapa(puntos: puntos), isNot(EscenaMapa(puntos: puntos, ruta: RutaCalculada.lineaRecta(guardia, usuario))));
  });
}
