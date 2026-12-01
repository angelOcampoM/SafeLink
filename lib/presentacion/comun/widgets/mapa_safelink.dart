// CAPA: PRESENTACIÓN — sistema de diseño (componente compartido)
// G-04 · G-06 Mapa real con flutter_map o modo simulado según AmbienteMapa.
// Solo dibuja EscenaMapa, ConfigMapa y RutaCalculada.
// No hace: no calcula distancias, rutas ni geocercas; no lee sensores ni repositorios.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../../dominio/dominio.dart';
import '../formato.dart';
import '../tema/theme.dart';
import 'ambiente_mapa.dart';
import 'map_placeholder.dart';
import 'sl_banner.dart';

/// Distancia que representa el borde del mapa simulado y radio de la geocerca.
const _metrosBordeMapa = 3000.0;
const _fraccionGeocerca = 0.08;

/// Zoom de calle cuando la escena solo tiene un punto.
const _zoomCalle = 16.0;

/// Mismo texto que usa UI-02 en el detalle cuando faltan coordenadas del usuario.
const _textoUbicacionNoDisponible = 'Ubicación no disponible';

/// Aviso cuando el proveedor de teselas no responde (el mapa queda sin fondo).
const _textoTeselasNoCargadas = 'No se pudieron cargar las teselas del mapa';

/// Mapa de SafeLink: en modo teselas usa [FlutterMap] con seguimiento de cámara;
/// en modo simulado delega a [MapPlaceholder] con la composición existente.
class MapaSafeLink extends StatefulWidget {
  const MapaSafeLink({
    super.key,
    required this.escena,
    required this.alto,
    this.mostrarRutaSimulada = false,
    this.distanciaMetros,
    this.etiquetaSemantica,
    @visibleForTesting this.controlador,
  });

  final EscenaMapa escena;
  final double alto;

  /// En modo simulado indica si se pinta la composición de ruta (navegación) o detalle.
  final bool mostrarRutaSimulada;

  /// Distancia ya calculada por el ViewModel; usada solo para el modo simulado y semántica.
  final double? distanciaMetros;

  /// Descripción accesible personalizada; si es nula se deriva de la escena.
  final String? etiquetaSemantica;

  /// Controlador inyectable en pruebas para inspeccionar cámara y seguimiento.
  @visibleForTesting
  final MapController? controlador;

  @override
  State<MapaSafeLink> createState() => _MapaSafeLinkState();
}

class _MapaSafeLinkState extends State<MapaSafeLink> {
  MapController? _controladorPropio;
  bool _siguiendo = true;
  bool _mapaListo = false;

  /// Se activa con el primer error de teselas; los siguientes no recompilan.
  bool _teselasFallaron = false;

  void _alFallarTesela() {
    if (_teselasFallaron || !mounted) return;
    setState(() => _teselasFallaron = true);
  }

  MapController get _controlador => widget.controlador ?? (_controladorPropio ??= MapController());

  @override
  void dispose() {
    _controladorPropio?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MapaSafeLink oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_siguiendo || widget.escena.faltaUbicacionUsuario || widget.escena.vacia) return;
    if (!_mismosPuntos(oldWidget.escena.puntos, widget.escena.puntos)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _siguiendo) _encuadrar();
      });
    }
  }

  bool _mismosPuntos(List<PuntoMapa> a, List<PuntoMapa> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].posicion != b[i].posicion || a[i].tipo != b[i].tipo) return false;
    }
    return true;
  }

  LatLng _latLng(PuntoGeo p) => LatLng(p.lat, p.lng);

  List<LatLng> _coordenadasUnicas(EscenaMapa escena) {
    final resultado = <LatLng>[];
    for (final p in escena.puntos) {
      final ll = _latLng(p.posicion);
      if (!resultado.contains(ll)) resultado.add(ll);
    }
    return resultado;
  }

  CameraFit? _encuadreDe(EscenaMapa escena) {
    final coords = _coordenadasUnicas(escena);
    if (coords.length < 2) return null;
    return CameraFit.coordinates(
      coordinates: coords,
      padding: const EdgeInsets.all(AppSpacing.xl),
      maxZoom: _zoomCalle,
    );
  }

  void _encuadrar() {
    if (!_mapaListo || widget.escena.vacia) return;
    final fit = _encuadreDe(widget.escena);
    if (fit != null) {
      _controlador.fitCamera(fit);
    } else if (widget.escena.centro != null) {
      _controlador.move(_latLng(widget.escena.centro!), _zoomCalle);
    }
  }

  void _recentrar() {
    _encuadrar();
    if (!_siguiendo) setState(() => _siguiendo = true);
  }

  String _descripcionSemantica() {
    if (widget.etiquetaSemantica != null) return widget.etiquetaSemantica!;
    final e = widget.escena;
    final hayUsuario = e.puntos.any((p) => p.tipo == TipoPuntoMapa.usuario);
    final hayGuardia = e.puntos.any((p) => p.tipo == TipoPuntoMapa.guardia);
    if (hayUsuario && hayGuardia) {
      final d = widget.distanciaMetros;
      return d == null
          ? 'Mapa: tu ubicación y la del usuario'
          : 'Mapa: tu ubicación y la del usuario, a ${Fmt.distance(d)}';
    }
    if (hayUsuario) return 'Mapa: ubicación del usuario';
    if (hayGuardia) return 'Mapa: tu ubicación';
    return 'Mapa';
  }

  @override
  Widget build(BuildContext context) {
    final escena = widget.escena;
    if (escena.faltaUbicacionUsuario || escena.vacia) {
      return Container(
        height: widget.alto,
        width: double.infinity,
        alignment: Alignment.center,
        padding: AppSpacing.card,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.brMd,
          border: Border.all(color: AppColors.border),
        ),
        child: const SlBanner(
          type: SlBannerType.warning,
          message: _textoUbicacionNoDisponible,
        ),
      );
    }

    final config = AmbienteMapa.de(context);
    final contenido = config.proveedor == ProveedorMapa.simulado
        ? _construirSimulado(escena)
        : _construirTeselas(context, escena, config);

    return Semantics(
      label: _descripcionSemantica(),
      child: contenido,
    );
  }

  Widget _construirSimulado(EscenaMapa escena) {
    PuntoMapa? usuario;
    PuntoMapa? guardia;
    for (final p in escena.puntos) {
      if (p.tipo == TipoPuntoMapa.usuario) usuario = p;
      if (p.tipo == TipoPuntoMapa.guardia) guardia = p;
    }

    if (widget.mostrarRutaSimulada || escena.ruta != null) {
      final d = widget.distanciaMetros ?? _metrosBordeMapa;
      final f = (d / _metrosBordeMapa).clamp(_fraccionGeocerca, 0.9).toDouble();
      return MapPlaceholder(
        height: widget.alto,
        showRoute: guardia != null,
        radiusFraction: _fraccionGeocerca,
        markers: [
          if (guardia != null)
            MapMarker(offset: Offset(-f, f), color: AppColors.info, icon: Icons.shield_rounded),
          MapMarker(
            offset: Offset.zero,
            color: AppColors.emergency,
            icon: Icons.person_pin_circle_rounded,
            heading: usuario?.rumbo,
          ),
        ],
      );
    }

    return MapPlaceholder(
      height: widget.alto,
      markers: [
        if (guardia != null)
          const MapMarker(offset: Offset(-0.5, 0.5), color: AppColors.info, icon: Icons.shield_rounded),
        MapMarker(
          offset: Offset.zero,
          color: AppColors.emergency,
          icon: Icons.person_pin_circle_rounded,
          heading: usuario?.rumbo,
        ),
      ],
    );
  }

  Widget _construirTeselas(BuildContext context, EscenaMapa escena, ConfigMapa config) {
    final centro = _latLng(escena.centro!);
    final encuadreInicial = _encuadreDe(escena);
    PuntoMapa? usuario;
    for (final p in escena.puntos) {
      if (p.tipo == TipoPuntoMapa.usuario) usuario = p;
    }

    final ruta = escena.ruta;
    final esLineaRecta = ruta != null && ruta.fuente == FuenteRuta.lineaRecta;
    final radio = escena.radioGeocercaMetros;

    return ClipRRect(
      borderRadius: AppRadius.brMd,
      child: SizedBox(
        height: widget.alto,
        width: double.infinity,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controlador,
              options: MapOptions(
                initialCenter: centro,
                initialZoom: _zoomCalle,
                initialCameraFit: encuadreInicial,
                backgroundColor: AppColors.surface,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onMapReady: () => _mapaListo = true,
                onPositionChanged: (_, conGesto) {
                  if (conGesto && _siguiendo && mounted) {
                    setState(() => _siguiendo = false);
                  }
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: config.urlTeselas,
                  userAgentPackageName: config.agenteUsuario,
                  errorTileCallback: (_, __, ___) => _alFallarTesela(),
                ),
                if (usuario != null && radio != null && radio > 0)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: _latLng(usuario.posicion),
                        radius: radio.toDouble(),
                        useRadiusInMeter: true,
                        color: AppColors.info.withValues(alpha: 0.12),
                        borderColor: AppColors.info.withValues(alpha: 0.6),
                        borderStrokeWidth: 2,
                      ),
                    ],
                  ),
                if (ruta != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: ruta.puntos.map(_latLng).toList(),
                        color: AppColors.info,
                        strokeWidth: 4,
                        pattern: esLineaRecta
                            ? StrokePattern.dashed(segments: const [8, 6])
                            : const StrokePattern.solid(),
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    for (final punto in escena.puntos) _marcadorDe(punto),
                  ],
                ),
                RichAttributionWidget(
                  alignment: AttributionAlignment.bottomRight,
                  showFlutterMapAttribution: false,
                  popupBackgroundColor: AppColors.surface,
                  attributions: [
                    LogoSourceAttribution(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.9),
                          borderRadius: AppRadius.brSm,
                        ),
                        child: Text(
                          config.atribucion,
                          style: context.text.labelSmall?.copyWith(color: AppColors.textPrimary),
                        ),
                      ),
                    ),
                    TextSourceAttribution(config.atribucion),
                  ],
                ),
              ],
            ),
            if (_teselasFallaron)
              const Positioned(
                top: AppSpacing.xs,
                left: AppSpacing.xs,
                right: AppSpacing.xs,
                child: SlBanner(
                  type: SlBannerType.info,
                  message: _textoTeselasNoCargadas,
                ),
              ),
            if (esLineaRecta)
              Positioned(
                left: AppSpacing.xs,
                bottom: AppSpacing.xs,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.9),
                    borderRadius: AppRadius.brSm,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    'Línea recta',
                    style: context.text.labelSmall?.copyWith(color: AppColors.textPrimary),
                  ),
                ),
              ),
            if (!_siguiendo)
              Positioned(
                top: AppSpacing.xs,
                right: AppSpacing.xs,
                child: Semantics(
                  button: true,
                  label: 'Centrar el mapa',
                  excludeSemantics: true,
                  child: Tooltip(
                    message: 'Centrar el mapa',
                    child: FilledButton.tonalIcon(
                      onPressed: _recentrar,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.surface.withValues(alpha: 0.92),
                        foregroundColor: AppColors.textPrimary,
                        minimumSize: const Size(AppSpacing.xxl, AppSpacing.xxl),
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadius.brPill,
                          side: BorderSide(color: AppColors.border),
                        ),
                      ),
                      icon: const Icon(Icons.my_location_rounded, size: AppSizes.iconSm),
                      label: Text(
                        'Centrar',
                        style: context.text.labelMedium?.copyWith(color: AppColors.textPrimary),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Marker _marcadorDe(PuntoMapa punto) {
    final esUsuario = punto.tipo == TipoPuntoMapa.usuario;
    final color = esUsuario ? AppColors.emergency : AppColors.info;
    final icono = esUsuario ? Icons.person_pin_circle_rounded : Icons.shield_rounded;
    final conCono = esUsuario && punto.rumbo != null;
    final tamano = conCono ? 112.0 : 36.0;

    return Marker(
      point: _latLng(punto.posicion),
      width: tamano,
      height: tamano,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (conCono) ConoRumboMapa(rumbo: punto.rumbo!, color: color),
          _PinMapa(color: color, icono: icono),
        ],
      ),
    );
  }
}

class _PinMapa extends StatelessWidget {
  const _PinMapa({required this.color, required this.icono});

  final Color color;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.onAccent, width: 2),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 12)],
      ),
      child: Icon(icono, size: AppSizes.iconSm, color: AppColors.onAccent),
    );
  }
}

/// Abanico de ~60° rotado [rumbo] grados desde el norte (0° = arriba).
class ConoRumboMapa extends StatelessWidget {
  const ConoRumboMapa({super.key, required this.rumbo, required this.color});

  final int rumbo;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: rumbo * math.pi / 180,
      child: SizedBox(
        width: 112,
        height: 112,
        child: CustomPaint(painter: _ConoRumboPainter(color: color)),
      ),
    );
  }
}

class _ConoRumboPainter extends CustomPainter {
  const _ConoRumboPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final len = size.shortestSide / 2;
    // Apunta al norte (-90°); la rotación exterior lo orienta a `rumbo`.
    const norte = -math.pi / 2;
    const semiApertura = math.pi / 6; // 30° a cada lado → abanico de 60°.
    final path = Path()
      ..moveTo(c.dx, c.dy)
      ..lineTo(c.dx + len * math.cos(norte - semiApertura), c.dy + len * math.sin(norte - semiApertura))
      ..arcToPoint(
        Offset(c.dx + len * math.cos(norte + semiApertura), c.dy + len * math.sin(norte + semiApertura)),
        radius: Radius.circular(len),
      )
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: len)),
    );
  }

  @override
  bool shouldRepaint(covariant _ConoRumboPainter old) => old.color != color;
}
