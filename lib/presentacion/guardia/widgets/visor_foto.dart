// CAPA: PRESENTACIÓN — widgets del guardia
// G-04 Visor de la foto de evidencia a pantalla completa.
// Solo muestra la imagen que recibe: no guarda, no comparte ni descarga (D23).

import 'package:flutter/material.dart';

import '../../comun/tema/theme.dart';
import '../../comun/widgets/widgets.dart';

/// Transición compartida entre la miniatura (`BoxFit.cover` + bordes
/// redondeados) y el visor (`BoxFit.contain` sin bordes) para evitar saltos
/// visibles durante el vuelo del `Hero`.
HeroFlightShuttleBuilder vueloHeroFoto(String url) {
  return (_, animation, __, ___, ____) => AnimatedBuilder(
        animation: animation,
        builder: (_, __) {
          final t = Curves.easeInOut.transform(animation.value);
          final radio = BorderRadius.lerp(AppRadius.brMd, BorderRadius.zero, t) ?? BorderRadius.zero;
          return ClipRRect(
            borderRadius: radio,
            child: Image.network(
              url,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          );
        },
      );
}

/// Foto de evidencia a pantalla completa, con zoom y botón de cerrar.
///
/// Se abre como ruta propia con [abrir]; no está en `go_router` porque no tiene
/// enlace ni debe abrirse desde una notificación.
class VisorFoto extends StatefulWidget {
  const VisorFoto({super.key, required this.url, required this.etiqueta, this.heroTag});

  final String url;

  /// Texto para lectores de pantalla: "Fotografía del entorno de la alerta".
  final String etiqueta;

  /// Mismo tag que la miniatura de `FotoEvidencia`, para la transición.
  final String? heroTag;

  /// Abre el visor encima de la pantalla actual.
  static Future<void> abrir(
    BuildContext context, {
    required String url,
    required String etiqueta,
    String? heroTag,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => VisorFoto(url: url, etiqueta: etiqueta, heroTag: heroTag),
      ),
    );
  }

  @override
  State<VisorFoto> createState() => _VisorFotoState();
}

class _VisorFotoState extends State<VisorFoto> {
  final _transformacion = TransformationController();
  Offset? _puntoDobleToque;

  /// Escala del doble toque: alterna entre la foto completa y el doble.
  static const _zoom = 2.0;

  @override
  void dispose() {
    _transformacion.dispose();
    super.dispose();
  }

  void _reiniciarZoom() {
    if (_transformacion.value != Matrix4.identity()) {
      _transformacion.value = Matrix4.identity();
    }
  }

  void _cerrar() {
    _reiniciarZoom();
    Navigator.of(context).pop();
  }

  void _alternarZoom() {
    final escala = _transformacion.value.getMaxScaleOnAxis();
    if (escala > 1.0) {
      _reiniciarZoom();
      return;
    }
    final punto = _puntoDobleToque;
    if (punto == null) {
      _transformacion.value = Matrix4.diagonal3Values(_zoom, _zoom, 1);
      return;
    }
    // Mantiene el punto tocado fijo bajo el dedo al duplicar la escala.
    final dx = -punto.dx * (_zoom - 1);
    final dy = -punto.dy * (_zoom - 1);
    _transformacion.value = Matrix4.diagonal3Values(_zoom, _zoom, 1)..setTranslationRaw(dx, dy, 0);
  }

  @override
  Widget build(BuildContext context) {
    final foto = Image.network(
      widget.url,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      semanticLabel: widget.etiqueta,
      errorBuilder: (_, __, ___) => Center(
        child: Padding(
          padding: AppSpacing.screen,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(
                  Icons.broken_image_outlined,
                  color: AppColors.textMuted,
                  size: AppSizes.iconLg,
                ),
              ),
              AppSpacing.gapMd,
              Text(
                'No se pudo cargar la foto',
                style: context.text.bodyMedium?.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      loadingBuilder: (_, child, progreso) => progreso == null ? child : const Center(child: LoadingView()),
    );

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _reiniciarZoom();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onDoubleTapDown: (detalles) => _puntoDobleToque = detalles.localPosition,
                onDoubleTap: _alternarZoom,
                child: InteractiveViewer(
                  transformationController: _transformacion,
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: widget.heroTag == null
                        ? foto
                        : Hero(
                            tag: widget.heroTag!,
                            flightShuttleBuilder: vueloHeroFoto(widget.url),
                            child: foto,
                          ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: IconButton(
                    tooltip: 'Cerrar',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.background.withValues(alpha: 0.72),
                      foregroundColor: AppColors.textPrimary,
                      minimumSize: const Size(AppSpacing.xxl, AppSpacing.xxl),
                      shape: const CircleBorder(),
                      side: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
                    ),
                    icon: const Icon(Icons.close_rounded, size: AppSizes.iconMd),
                    onPressed: _cerrar,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
