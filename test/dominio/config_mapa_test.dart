// D58 · LOGIC-03: el mapa real usa teselas configurables; en pruebas y escritorio, el dibujo.
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/dominio/dominio.dart';

void main() {
  test('por defecto usa el dibujo simulado con la URL y la atribución de OSM', () {
    const config = ConfigMapa();

    expect(config.proveedor, ProveedorMapa.simulado);
    expect(config.urlTeselas, 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
    expect(config.atribucion, '© OpenStreetMap contributors');
    expect(config.agenteUsuario, 'com.utez.safelink');
    expect(ConfigMapa.simulada.proveedor, ProveedorMapa.simulado);
  });

  test('MAPA=simulado deja el dibujo aunque sea un teléfono', () {
    final config = ConfigMapa.desdeEntorno(
      modo: 'simulado',
      url: '',
      atribucion: '',
      plataformaConMapa: true,
    );

    expect(config.proveedor, ProveedorMapa.simulado);
  });

  test('sin plataforma con mapa (pruebas y escritorio) deja el dibujo', () {
    final config = ConfigMapa.desdeEntorno(
      modo: '',
      url: 'https://teselas.example.com/{z}/{x}/{y}.png',
      atribucion: 'Ejemplo',
      plataformaConMapa: false,
    );

    expect(config.proveedor, ProveedorMapa.simulado);
    expect(config.atribucion, 'Ejemplo');
  });

  test('en el teléfono usa las teselas públicas por defecto', () {
    final config = ConfigMapa.desdeEntorno(
      modo: '',
      url: '',
      atribucion: '',
      plataformaConMapa: true,
    );

    expect(config.proveedor, ProveedorMapa.teselas);
    expect(config.urlTeselas, 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
    expect(config.atribucion, '© OpenStreetMap contributors');
    expect(config.agenteUsuario, 'com.utez.safelink');
  });

  test('usa la URL y la atribución configuradas cuando son válidas', () {
    final config = ConfigMapa.desdeEntorno(
      modo: '',
      url: 'https://teselas.example.com/{z}/{x}/{y}.png',
      atribucion: 'Teselas del equipo',
      plataformaConMapa: true,
    );

    expect(config.proveedor, ProveedorMapa.teselas);
    expect(config.urlTeselas, 'https://teselas.example.com/{z}/{x}/{y}.png');
    expect(config.atribucion, 'Teselas del equipo');
  });

  test('una URL inválida deja el dibujo y no se registra en el resultado', () {
    for (final url in [
      'http://teselas.example.com/{z}/{x}/{y}.png',
      'https://teselas.example.com/z/x/y.png',
      'https://teselas.example.com/{z}/{x}.png',
    ]) {
      final config = ConfigMapa.desdeEntorno(
        modo: '',
        url: url,
        atribucion: '',
        plataformaConMapa: true,
      );

      expect(config.proveedor, ProveedorMapa.simulado, reason: 'URL inválida: $url');
      expect(config.urlTeselas, isNot(url));
    }
  });
}
