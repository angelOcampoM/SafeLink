// CAPA: DOMINIO — configuración del mapa (G-04, G-06)
// Decide si se usan teselas reales o el dibujo simulado, con la URL y la atribución que
// llegan por `--dart-define`. Dart puro: no descarga teselas ni pinta (eso es UI-01).
// No hace: no elige el widget del mapa, no calcula rutas y no conoce Flutter.

import 'dart:developer' as developer;

enum ProveedorMapa { teselas, simulado }

class ConfigMapa {
  const ConfigMapa({
    this.proveedor = ProveedorMapa.simulado,
    this.urlTeselas = urlTeselasPorDefecto,
    this.atribucion = atribucionPorDefecto,
  });

  static const urlTeselasPorDefecto = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const atribucionPorDefecto = '© OpenStreetMap contributors';

  /// OSM bloquea las teselas cuando el agente es genérico (`com.example.app`, por ejemplo).
  final String agenteUsuario = 'com.utez.safelink';

  final ProveedorMapa proveedor;
  final String urlTeselas;
  final String atribucion;

  /// La configuración para pruebas y para el escritorio: el dibujo de siempre.
  static const simulada = ConfigMapa();

  /// Elige el proveedor desde el entorno. `MAPA=simulado` o una plataforma sin mapa real
  /// (`flutter test`, escritorio Windows) dejan el dibujo. Una URL inválida también, con un
  /// solo log que nunca incluye la URL (podría llevar una llave de servidor).
  factory ConfigMapa.desdeEntorno({
    required String modo,
    required String url,
    required String atribucion,
    required bool plataformaConMapa,
  }) {
    final textoAtribucion = atribucion.trim().isEmpty ? atribucionPorDefecto : atribucion;
    if (modo == 'simulado' || !plataformaConMapa) {
      return ConfigMapa(atribucion: textoAtribucion);
    }
    final textoUrl = url.trim();
    if (textoUrl.isEmpty) {
      return ConfigMapa(
        proveedor: ProveedorMapa.teselas,
        urlTeselas: urlTeselasPorDefecto,
        atribucion: textoAtribucion,
      );
    }
    if (!_urlValida(textoUrl)) {
      developer.log(
        'SafeLink: MAPA_TESELAS_URL inválida; se usa el mapa simulado.',
        name: 'config_mapa',
      );
      return ConfigMapa(atribucion: textoAtribucion);
    }
    return ConfigMapa(
      proveedor: ProveedorMapa.teselas,
      urlTeselas: textoUrl,
      atribucion: textoAtribucion,
    );
  }

  static bool _urlValida(String url) =>
      url.startsWith('https://') && url.contains('{z}') && url.contains('{x}') && url.contains('{y}');
}
