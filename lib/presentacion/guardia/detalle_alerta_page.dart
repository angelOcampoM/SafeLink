// CAPA: PRESENTACIÓN — View
// G-04 Detalle de alerta · G-05 Aceptación
// Pinta foto, mapa y datos; pasa la intención "Aceptar" y navega según el resultado.
// No valida si la alerta sigue disponible ni llama repositorios.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../dominio/dominio.dart';
import '../comun/rutas/app_routes.dart';
import '../comun/tema/theme.dart';
import '../comun/widgets/widgets.dart';
import 'detalle_alerta_view_model.dart';
import 'widgets/widgets_guardia.dart';

class DetalleAlertaPage extends StatefulWidget {
  const DetalleAlertaPage({super.key, required this.viewModel});
  final DetalleAlertaViewModel viewModel;

  @override
  State<DetalleAlertaPage> createState() => _DetalleAlertaPageState();
}

class _DetalleAlertaPageState extends State<DetalleAlertaPage> {
  late final DetalleAlertaViewModel vm = widget.viewModel;

  @override
  void initState() {
    super.initState();
    vm.cargar();
  }

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  Future<void> _alAceptar() async {
    final ok = await vm.aceptar();
    if (!mounted) return;
    if (ok) {
      context.pushReplacement(AppRoutes.guardNavigation(vm.alertaId));
    } else if (vm.error != null) {
      context.showSnack(vm.error!);
      if (vm.alertaTomada) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de alerta')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          if (vm.noDisponible) {
            return CenteredContent(
              padding: EdgeInsets.zero,
              child: EmptyState(
                icon: Icons.event_busy_rounded,
                color: AppColors.textMuted,
                title: 'Esta alerta ya no está disponible',
                message: 'Otro guardia la tomó o ya se cerró.',
                action: SlButton(
                  label: 'Volver a alertas',
                  expand: false,
                  onPressed: () => context.go(AppRoutes.guardAlerts),
                ),
              ),
            );
          }
          return SlStateView<DetalleAlerta>(
            estado: vm.estado,
            onRetry: vm.cargar,
            builder: (context, d) {
              final a = d.alerta;
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: AppSpacing.screen,
                      children: [
                        _EncabezadoUsuario(alerta: a),
                        AppSpacing.gapMd,
                        FotoEvidencia(url: a.fotoUrl, heroTag: 'foto-${a.id}'),
                        AppSpacing.gapMd,
                        MapaDetalleAlerta(escena: vm.escena, distancia: vm.distancia),
                        AppSpacing.gapMd,
                        TarjetaDatosAlerta(alerta: a, ahora: vm.ahora, distancia: vm.distancia),
                        if (a.estado != EstadoAlerta.buscando) ...[
                          AppSpacing.gapMd,
                          SlBanner(type: SlBannerType.warning, message: 'Esta alerta ya está ${a.estado.etiqueta.toLowerCase()}.'),
                        ],
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: AppSpacing.screen,
                      child: SlButton(
                        label: 'Aceptar alerta',
                        icon: Icons.check_rounded,
                        loading: vm.aceptando,
                        onPressed: vm.puedeAceptar ? _alAceptar : null,
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Nombre del usuario y chip del método. Si caben en una fila se dibuja la fila original; si no, se apilan.
class _EncabezadoUsuario extends StatelessWidget {
  const _EncabezadoUsuario({required this.alerta});
  final Alerta alerta;

  @override
  Widget build(BuildContext context) {
    final nombre = alerta.nombreUsuario ?? 'Usuario';
    final estiloNombre = context.text.headlineSmall;
    final estilo = alerta.metodo.style;
    final etiqueta = alerta.metodo == MetodoDisparo.dobleClicVolumen ? 'Urgente · ${estilo.label}' : estilo.label;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Mide el chip como lo pinta SlChip: relleno, borde, ícono de 14 y la etiqueta.
        final anchoChip = AppSpacing.sm * 2 + 2 + 14 + AppSpacing.xxs + _anchoDe(context, etiqueta, context.text.labelMedium);
        final anchoPalabra = nombre.split(' ').fold(0.0, (mayor, palabra) => math.max(mayor, _anchoDe(context, palabra, estiloNombre)));
        if (anchoPalabra + anchoChip <= constraints.maxWidth) {
          return Row(
            children: [
              Expanded(child: Text(nombre, style: estiloNombre)),
              TriggerChip(alerta.metodo),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(nombre, style: estiloNombre),
            AppSpacing.gapXs,
            TriggerChip(alerta.metodo),
          ],
        );
      },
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
