// Cálculo de contraste compartido por las pruebas de interfaz.
// Lo usan la prueba de piso 3:1 (`contraste_piso_3_1_test.dart`) y la matriz de calidad
// (`calidad_g02_g04_g06_test.dart`), para que las dos midan con el mismo criterio.

import 'package:flutter/material.dart';
import 'package:safelink/presentacion/comun/tema/theme.dart';

/// Piso de contraste WCAG para texto e íconos.
const pisoContraste = 3.0;

/// Contraste deseable, solo se informa.
const contrasteDeseable = 4.5;

/// Pintores internos de Flutter que solo dibujan bordes, divisores o indicadores y no cambian el fondo.
const _pintoresDeBorde = {'_ShapeBorderPainter', '_DividerPainter', '_IndicatorPainter'};

/// Fondos posibles detrás de un elemento: uno solo, o uno por cada color de un degradado.
typedef FondoContraste = ({List<Color> colores, bool indeterminado});

/// Un texto o ícono medido: su color real contra su peor fondo.
class MedidaContraste {
  const MedidaContraste(this.pantalla, this.tipo, this.texto, this.razon, this.fg, this.bg);
  final String pantalla;
  final String tipo;
  final String texto;
  final double razon;
  final Color fg;
  final Color bg;

  String get fila => '$pantalla|$tipo|$texto|${razon.toStringAsFixed(2)}|${hexColor(fg)}|${hexColor(bg)}';
}

String hexColor(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Contraste WCAG entre dos colores opacos.
double contraste(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  final claro = x > y ? x : y, oscuro = x > y ? y : x;
  return (claro + 0.05) / (oscuro + 0.05);
}

/// Fondo real detrás de [el]: se sube por los ancestros reuniendo las capas de color hasta la primera
/// opaca y se mezclan de abajo hacia arriba. Un degradado aporta un fondo por cada uno de sus colores
/// (luego se conserva el peor caso). Un `CustomPaint` con painter, o una decoración con imagen, antes de
/// esa capa dejan el fondo sin determinar. Devuelve también la opacidad acumulada que se le aplica al texto.
({FondoContraste fondo, double opacidad}) fondoDe(Element el) {
  final capas = <List<Color>>[];
  var opacidad = 1.0;
  var indeterminado = false;
  var opaco = false;
  el.visitAncestorElements((a) {
    final w = a.widget;
    List<Color> capa = const [];
    if (w is Opacity) {
      opacidad *= w.opacity;
    } else if (w is FadeTransition) {
      opacidad *= w.opacity.value;
    } else if (w is AnimatedOpacity) {
      opacidad *= w.opacity;
    } else if (w is Material) {
      final tema = Theme.of(a);
      final c = w.color ??
          switch (w.type) {
            MaterialType.canvas => tema.canvasColor,
            MaterialType.card => tema.cardColor,
            _ => null,
          };
      if (c != null) capa = [c];
    } else if (w is DecoratedBox) {
      final d = w.decoration;
      if (w.position == DecorationPosition.background) {
        final ({Color? color, Gradient? degradado, bool imagen}) p = switch (d) {
          BoxDecoration() => (color: d.color, degradado: d.gradient, imagen: d.image != null),
          ShapeDecoration() => (color: d.color, degradado: d.gradient, imagen: d.image != null),
          _ => (color: null, degradado: null, imagen: true),
        };
        if (p.imagen) indeterminado = true;
        // El degradado se pinta encima del color de la misma decoración.
        if (p.degradado != null) {
          capa = p.degradado!.colors;
        } else if (p.color != null) {
          capa = [p.color!];
        }
      }
    } else if (w is ColoredBox) {
      capa = [w.color];
    } else if (w is Scaffold) {
      capa = [w.backgroundColor ?? Theme.of(a).scaffoldBackgroundColor];
    } else if (w is CustomPaint && w.painter != null && !_pintoresDeBorde.contains(w.painter.runtimeType.toString())) {
      indeterminado = true;
    }
    if (capa.isNotEmpty && capa.every((c) => c.a > 0)) {
      capas.add(capa);
      if (capa.every((c) => c.a >= 1)) opaco = true;
    }
    return !opaco;
  });
  var fondos = <Color>[AppColors.background];
  for (final capa in capas.reversed) {
    fondos = [for (final base in fondos) for (final c in capa) Color.alphaBlend(c, base)];
  }
  return (fondo: (colores: fondos, indeterminado: indeterminado), opacidad: opacidad);
}

/// Único caso exento del piso: el texto y el ícono de un botón deshabilitado o cargando (un `SlButton`
/// cargando también llega sin callback). Motivo: 'componente inactivo, exento de contraste'.
bool enBotonInactivo(Element el) {
  var inactivo = false;
  el.visitAncestorElements((a) {
    final w = a.widget;
    if (w is ButtonStyleButton) {
      inactivo = !w.enabled;
      return false;
    }
    return true;
  });
  return inactivo;
}

/// Mide el texto y los íconos de los `RichText` de [elementos]. Los íconos de Flutter son un `RichText`
/// de un solo glifo en una fuente de íconos, así que se recorren juntos.
///
/// Un texto sin color o sin fondo determinable no tiene medida: se devuelve en `sinFondo` (es un fallo,
/// no una exención). Los de un botón inactivo se anotan en [exentos] y no se miden. Los que van sobre un
/// degradado se anotan en [degradados] con su peor caso.
({List<MedidaContraste> medidas, List<String> sinFondo}) medirContraste(
  Iterable<Element> elementos,
  String pantalla, {
  List<String>? exentos,
  List<String>? degradados,
}) {
  final medidas = <MedidaContraste>[];
  final sinFondo = <String>[];
  for (final el in elementos) {
    final caja = el.renderObject;
    if (caja is! RenderBox || !caja.hasSize || caja.size.isEmpty) continue;
    final rich = el.widget as RichText;
    final hojas = <(String, TextStyle?)>[];
    void visitar(InlineSpan s, TextStyle? heredado) {
      if (s is! TextSpan) return;
      final estilo = heredado == null ? s.style : heredado.merge(s.style);
      final t = s.text;
      if (t != null && t.trim().isNotEmpty) hojas.add((t, estilo));
      for (final h in s.children ?? const <InlineSpan>[]) {
        visitar(h, estilo);
      }
    }

    visitar(rich.text, null);
    if (hojas.isEmpty) continue;
    final f = fondoDe(el);
    if (f.opacidad <= 0) continue;
    if (enBotonInactivo(el)) {
      exentos?.add('$pantalla|${hojas.map((h) => h.$1.trim()).join(' ')}');
      continue;
    }
    for (final (texto, estilo) in hojas) {
      final color = estilo?.color;
      if (color == null || f.fondo.indeterminado) {
        sinFondo.add('$pantalla|${color == null ? 'sin color de texto' : 'fondo indeterminado'}|${texto.trim()}');
        continue;
      }
      // Con un degradado se mide contra cada uno de sus colores y se queda el peor caso.
      var fg = color, bg = f.fondo.colores.first;
      var peor = double.infinity;
      for (final fondo in f.fondo.colores) {
        final candidato = Color.alphaBlend(color.withValues(alpha: color.a * f.opacidad), fondo);
        final r = contraste(candidato, fondo);
        if (r < peor) {
          peor = r;
          fg = candidato;
          bg = fondo;
        }
      }
      final familia = estilo?.fontFamily ?? '';
      final esIcono = familia.contains('Icons') || familia.contains('Symbols');
      final etiqueta = esIcono ? 'U+${texto.runes.first.toRadixString(16).toUpperCase()}' : texto.trim().replaceAll('\n', ' ');
      medidas.add(
        MedidaContraste(
          pantalla,
          esIcono ? 'icono' : 'texto',
          etiqueta.length > 40 ? '${etiqueta.substring(0, 40)}...' : etiqueta,
          peor,
          fg,
          bg,
        ),
      );
      if (degradados != null && f.fondo.colores.length > 1) {
        degradados.add('${medidas.last.fila}|fondos=${f.fondo.colores.map(hexColor).join(',')}');
      }
    }
  }
  return (medidas: medidas, sinFondo: sinFondo);
}
