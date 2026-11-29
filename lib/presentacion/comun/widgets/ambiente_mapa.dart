// CAPA: PRESENTACIÓN — sistema de diseño (componente compartido)
// Entrega la configuración del mapa (teselas reales o modo simulado) a los widgets
// descendientes. No hace: no lee variables de entorno ni dibuja el mapa.

import 'package:flutter/widgets.dart';

import '../../../dominio/dominio.dart';

/// Publica [ConfigMapa] en el árbol de widgets para [MapaSafeLink].
///
/// Si no hay ningún [AmbienteMapa] arriba (por ejemplo en pruebas de widgets
/// aislados), [de] devuelve [ConfigMapa.simulada].
class AmbienteMapa extends InheritedWidget {
  const AmbienteMapa({
    super.key,
    required this.config,
    required super.child,
  });

  final ConfigMapa config;

  static ConfigMapa de(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AmbienteMapa>()?.config ?? ConfigMapa.simulada;
  }

  @override
  bool updateShouldNotify(AmbienteMapa oldWidget) =>
      oldWidget.config.proveedor != config.proveedor ||
      oldWidget.config.urlTeselas != config.urlTeselas ||
      oldWidget.config.atribucion != config.atribucion;
}
