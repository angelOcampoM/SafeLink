// CAPA: PRESENTACIÓN — View
// G-02 Recepción (banner "Alerta entrante") · G-03 Listado por cercanía y prioridad, con filtros · Fuera de turno
// Pinta el turno, el banner de alerta entrante, los filtros y el listado con pull-to-refresh.
// No escucha streams, no filtra ni ordena y no sabe de dónde vienen las alertas.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../dominio/dominio.dart';
import '../comun/estado_vista.dart';
import '../comun/rutas/app_routes.dart';
import '../comun/tema/theme.dart';
import '../comun/widgets/widgets.dart';
import 'listado_alertas_view_model.dart';
import 'recarga_al_volver.dart';
import 'widgets/widgets_guardia.dart';

class ListadoAlertasPage extends StatefulWidget {
  const ListadoAlertasPage({super.key, required this.viewModel});
  final ListadoAlertasViewModel viewModel;

  @override
  State<ListadoAlertasPage> createState() => _ListadoAlertasPageState();
}

class _ListadoAlertasPageState extends State<ListadoAlertasPage> with RecargaAlVolver {
  late final ListadoAlertasViewModel vm = widget.viewModel;
  late final AppLifecycleListener _ciclo;

  static const _margenFila = EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm);

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onResume: vm.revisarAvisos);
    vm.iniciar();
  }

  @override
  void alVolverAVerse() => vm.revisarAvisos();

  @override
  void dispose() {
    _ciclo.dispose();
    vm.dispose();
    super.dispose();
  }

  Future<void> _verEntrante(String id) async {
    if (!await vm.abrirEntrante()) return;
    if (!mounted) return;
    context.push(AppRoutes.guardIncoming(id));
  }

  /// Hoja inferior con opciones; solo avisa si se eligió una (cerrarla no cambia nada).
  Future<void> _elegir<T>(String titulo, List<T> valores, String Function(T) etiqueta, T actual, ValueChanged<T> alElegir) async {
    final i = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => HojaOpciones(titulo: titulo, opciones: [for (final v in valores) etiqueta(v)], seleccionada: valores.indexOf(actual)),
    );
    if (i != null) alElegir(valores[i]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alertas cercanas')),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => SlStateView<Guardia>(
          estado: vm.perfil,
          onRetry: vm.recargar,
          // Con el perfil listo, el pull-to-refresh lo pone la vista interna: dos
          // RefreshIndicator anidados sin un Scrollable en medio dibujan dos spinners.
          onRefresh: vm.perfil is Listo ? null : vm.recargar,
          builder: (context, guardia) {
            final motivo = vm.motivoNoDisponible;
            if (motivo != null) return SinRecibirAlertasView(motivo: motivo, onRefresh: vm.recargar);
            final entrante = vm.entrante;
            final f = vm.filtro;
            return RefreshIndicator(
              onRefresh: vm.recargar,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Padding(padding: _margenFila, child: BarraTurno(guardia: guardia)),
                        if (vm.mostrarAvisoPermisos)
                          Padding(
                            padding: _margenFila,
                            child: SlBanner(
                              type: SlBannerType.warning,
                              title: vm.faltaNotificaciones
                                  ? 'Notificaciones desactivadas'
                                  : 'Activa las alertas a pantalla completa',
                              message: vm.faltaNotificaciones
                                  ? 'Sin este permiso no te llegarán alertas con la app cerrada.'
                                  : 'Android pide activarlo a mano: en Ajustes, entra a «Notificaciones de pantalla completa» y activa SafeLink. Así la alerta se ve aunque el teléfono esté bloqueado.',
                              action: TextButton(
                                onPressed: vm.abrirAjustesAvisos,
                                child: const Text('Abrir ajustes'),
                              ),
                            ),
                          ),
                        if (vm.mostrarAvisoBateria)
                          Padding(
                            padding: _margenFila,
                            child: SlBanner(
                              type: SlBannerType.info,
                              title: 'Ahorro de batería activo',
                              message: 'El sistema puede retrasar las alertas. En Ajustes, quita a SafeLink de la optimización de batería.',
                              action: TextButton(
                                onPressed: vm.abrirAjustesBateria,
                                child: const Text('Abrir ajustes'),
                              ),
                            ),
                          ),
                        if (entrante != null)
                          Padding(
                            padding: _margenFila,
                            child: BannerAlertaEntrante(
                              entrante: entrante,
                              onVer: () => _verEntrante(entrante.alerta.id),
                              onOcultar: vm.descartarEntrante,
                            ),
                          ),
                        FiltrosListado(
                          filtro: f,
                          onDistancia: () => _elegir<int?>(
                            'Distancia',
                            [null, ...FiltroAlertasDisponibles.distancias],
                            etiquetaDistancia,
                            f.distanciaMaxMetros,
                            vm.cambiarDistancia,
                          ),
                          onEvidencia: () => _elegir('Evidencia', FiltroEvidencia.values, (e) => e.etiqueta, f.evidencia, vm.cambiarEvidencia),
                          onOrden: () => _elegir('Ordenar por', OrdenAlertasDisponibles.values, (o) => o.etiqueta, f.orden, vm.cambiarOrden),
                          onMetodo: vm.cambiarMetodo,
                          onLimpiar: vm.limpiarFiltros,
                        ),
                      ],
                    ),
                  ),
                  ..._contenido(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Estado del listado como slivers: todos los items se construyen sin importar lo que ocupe el encabezado.
  List<Widget> _contenido() {
    final f = vm.filtro;
    if (vm.estado is! Listo<List<AlertaPriorizada>>) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: SlStateView<List<AlertaPriorizada>>(
            estado: vm.estado,
            onRetry: vm.recargar,
            empty: const EmptyState(
              icon: Icons.shield_outlined,
              color: AppColors.success,
              title: 'Todo tranquilo',
              message: 'No hay alertas en tu zona. Te avisaremos en cuanto llegue una.',
            ),
            builder: (_, __) => const SizedBox.shrink(),
          ),
        ),
      ];
    }
    final lista = vm.filtradas;
    if (lista.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.filter_alt_off_outlined,
            title: 'Sin alertas con estos filtros',
            message: 'Hay alertas en tu zona que no coinciden con lo que elegiste.',
            action: SlButton(label: 'Limpiar filtros', expand: false, variant: SlButtonVariant.secondary, onPressed: vm.limpiarFiltros),
          ),
        ),
      ];
    }
    final contador = f.filtraAlertas ? '${lista.length} de ${vm.total} alertas' : '${vm.total} alertas';
    return [
      SliverPadding(
        padding: AppSpacing.screen,
        sliver: SliverList.separated(
          itemCount: lista.length + 1,
          separatorBuilder: (_, __) => AppSpacing.gapSm,
          itemBuilder: (context, i) => i == 0
              ? Text(contador, style: context.text.bodySmall)
              : AlertCard(
                  alert: lista[i - 1].alerta,
                  now: vm.ahora,
                  distanceMeters: lista[i - 1].distanciaMetros,
                  showStatus: false,
                  onTap: () => context.push(AppRoutes.guardAlertDetail(lista[i - 1].alerta.id)),
                ),
        ),
      ),
    ];
  }
}
