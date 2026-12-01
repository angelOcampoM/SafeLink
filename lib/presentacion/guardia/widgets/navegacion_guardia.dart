// CAPA: PRESENTACIÓN — widgets del guardia
// G-06 Ruta hacia el usuario · G-07 Llegada · Esperando confirmación / atendida / escalada / terminada
// Mapa de la ruta, tarjeta de usuario y distancia, y los estados finales de la atención.
// No hacen: no calculan geocercas, no marcan la llegada ni navegan; avisan con callbacks.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../dominio/dominio.dart';
import '../../comun/formato.dart';
import '../../comun/tema/theme.dart';
import '../../comun/widgets/widgets.dart';

/// Alto del mapa de la ruta (aún no hay token en AppSizes).
const _altoMapaRuta = 300.0;

/// Mapa de la ruta hacia el usuario (G-06).
class MapaRutaGuardia extends StatelessWidget {
  const MapaRutaGuardia({super.key, required this.escena, required this.distancia});
  final EscenaMapa? escena;
  final double? distancia;

  @override
  Widget build(BuildContext context) {
    final e = escena;
    if (e == null) return const SizedBox(height: _altoMapaRuta);
    return MapaSafeLink(
      escena: e,
      alto: _altoMapaRuta,
      mostrarRutaSimulada: true,
      distanciaMetros: distancia,
    );
  }
}

/// Nombre y teléfono del usuario con la distancia restante y el tiempo estimado (G-06).
class TarjetaUsuarioDistancia extends StatelessWidget {
  const TarjetaUsuarioDistancia({
    super.key,
    required this.alerta,
    required this.distancia,
    required this.dentro,
    this.segundosEstimados,
  });
  final Alerta alerta;

  /// `null` mientras no hay ubicación del guardia o del usuario.
  final double? distancia;
  final bool dentro;

  /// `null` mientras no se sabe dónde está el guardia.
  final int? segundosEstimados;

  @override
  Widget build(BuildContext context) {
    final d = distancia;
    final nombre = alerta.nombreUsuario ?? 'Usuario';
    final telefono = alerta.telefonoUsuario == null ? '' : Fmt.phone(alerta.telefonoUsuario!);
    final estiloNombre = context.text.titleMedium;
    final estiloTelefono = context.text.bodySmall;
    final estiloEspera = context.text.titleMedium?.copyWith(color: AppColors.textMuted);
    final estiloDistancia = context.text.displaySmall?.copyWith(color: dentro ? AppColors.success : AppColors.info);
    final detalle = dentro
        ? 'Dentro de la zona'
        : segundosEstimados == null
            ? 'restantes'
            : 'restantes · llegada en ~${Fmt.duration(segundosEstimados!)}';
    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nombre, style: estiloNombre),
        Text(telefono, style: estiloTelefono),
      ],
    );
    Widget distanciaRestante(CrossAxisAlignment alineacion) => Column(
          crossAxisAlignment: alineacion,
          children: [
            Text(Fmt.distance(d!), style: estiloDistancia),
            Text(detalle, style: estiloTelefono),
          ],
        );
    return SlCard(
      // Si la fila original cabe se dibuja tal cual; si no, se apilan los datos y la distancia.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final anchoDerecha = d == null
              ? _anchoDe(context, 'Calculando ubicación…', estiloEspera)
              : math.max(_anchoDe(context, Fmt.distance(d), estiloDistancia), _anchoDe(context, detalle, estiloTelefono));
          final anchoMinimoIzquierda = math.max(
            _anchoPalabraLarga(context, nombre, estiloNombre),
            _anchoPalabraLarga(context, telefono, estiloTelefono),
          );
          if (anchoMinimoIzquierda + anchoDerecha <= constraints.maxWidth) {
            return Row(
              children: [
                Expanded(child: datos),
                if (d == null) Text('Calculando ubicación…', style: estiloEspera) else distanciaRestante(CrossAxisAlignment.end),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              datos,
              AppSpacing.gapSm,
              if (d == null) Text('Calculando ubicación…', style: estiloEspera) else distanciaRestante(CrossAxisAlignment.start),
            ],
          );
        },
      ),
    );
  }
}

double _anchoDe(BuildContext context, String texto, TextStyle? estilo) {
  final pintor = TextPainter(
    text: TextSpan(text: texto, style: DefaultTextStyle.of(context).style.merge(estilo)),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final ancho = pintor.width;
  pintor.dispose();
  return ancho;
}

double _anchoPalabraLarga(BuildContext context, String texto, TextStyle? estilo) =>
    texto.split(' ').fold(0.0, (mayor, palabra) => math.max(mayor, _anchoDe(context, palabra, estilo)));

/// El guardia ya llegó; falta que el usuario confirme.
class EsperandoConfirmacionView extends StatelessWidget {
  const EsperandoConfirmacionView({super.key});

  @override
  Widget build(BuildContext context) {
    return const CenteredContent(
      padding: EdgeInsets.zero,
      child: EmptyState(
        icon: Icons.hourglass_top_rounded,
        color: AppColors.info,
        title: 'Esperando confirmación',
        message: 'Registramos tu llegada. El usuario debe confirmar que fue atendido para cerrar la alerta.',
      ),
    );
  }
}

/// El usuario confirmó la atención.
class AlertaAtendidaView extends StatelessWidget {
  const AlertaAtendidaView({super.key, required this.alerta, required this.onVolver});
  final Alerta alerta;
  final VoidCallback onVolver;

  @override
  Widget build(BuildContext context) {
    return CenteredContent(
      padding: EdgeInsets.zero,
      child: EmptyState(
        icon: Icons.check_circle_rounded,
        color: AppColors.success,
        title: 'Alerta atendida',
        message: '${alerta.nombreUsuario ?? 'El usuario'} confirmó la atención. ¡Buen trabajo!',
        action: SlButton(label: 'Volver al listado', expand: false, onPressed: onVolver),
      ),
    );
  }
}

/// La alerta pasó al administrador.
class AlertaEscaladaView extends StatelessWidget {
  const AlertaEscaladaView({super.key, required this.alerta, required this.onVolver});
  final Alerta alerta;
  final VoidCallback onVolver;

  @override
  Widget build(BuildContext context) {
    return CenteredContent(
      padding: EdgeInsets.zero,
      child: EmptyState(
        icon: Icons.priority_high_rounded,
        color: AppColors.warning,
        title: 'Alerta escalada',
        message: 'El administrador revisará esta alerta (${alerta.razonEscalamiento?.etiqueta ?? 'escalada'}).',
        action: SlButton(label: 'Volver al listado', expand: false, onPressed: onVolver),
      ),
    );
  }
}

/// La alerta terminó sin confirmación del usuario o fue resuelta por administración (G-06).
class AlertaTerminadaView extends StatelessWidget {
  const AlertaTerminadaView({super.key, required this.alerta, required this.onVolver});
  final Alerta alerta;
  final VoidCallback onVolver;

  @override
  Widget build(BuildContext context) {
    return CenteredContent(
      padding: EdgeInsets.zero,
      child: EmptyState(
        icon: Icons.event_busy_rounded,
        color: AppColors.textMuted,
        title: alerta.estado.etiqueta,
        message: 'Esta alerta terminó. Ya no necesitas ir al lugar.',
        action: SlButton(label: 'Volver al listado', expand: false, onPressed: onVolver),
      ),
    );
  }
}
