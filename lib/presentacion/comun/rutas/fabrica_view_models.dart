// CAPA: PRESENTACIÓN — patrón Factory de ViewModels
// El router le pide a esta fábrica el ViewModel de cada ruta. Recibe por
// constructor los CONTRATOS de datos (nunca las implementaciones): main.dart
// decide si son de memoria o de la nube.
// No hace: no pinta, no navega y no guarda estado propio.

import '../../../datos/abridor_enlaces.dart';
import '../../../datos/admin_repository.dart';
import '../../../datos/alerta_guardia_repository.dart';
import '../../../datos/alerta_usuario_repository.dart';
import '../../../datos/avisos_push.dart';
import '../../../datos/notificaciones_alerta.dart';
import '../../../datos/proveedor_ruta.dart';
import '../../../datos/sensores.dart';
import '../../../dominio/configuracion.dart';
import '../../../dominio/punto_geo.dart';
import '../../admin/cobertura_guardia_view_model.dart';
import '../../admin/detalle_alerta_admin_view_model.dart';
import '../../admin/detalle_escalada_view_model.dart';
import '../../admin/editar_guardia_view_model.dart';
import '../../admin/escaladas_view_model.dart';
import '../../admin/guardias_view_model.dart';
import '../../admin/historial_view_model.dart';
import '../../admin/metricas_guardia_view_model.dart';
import '../../admin/panel_view_model.dart';
import '../../auth/login_view_model.dart';
import '../../auth/registro_view_model.dart';
import '../../guardia/alerta_entrante_view_model.dart';
import '../../guardia/coordinador_avisos.dart';
import '../../guardia/detalle_alerta_view_model.dart';
import '../../guardia/historial_guardia_view_model.dart';
import '../../guardia/inicio_guardia_view_model.dart';
import '../../guardia/listado_alertas_view_model.dart';
import '../../guardia/navegacion_view_model.dart';
import '../../guardia/seguimiento_guardia.dart';
import '../../sesion/sesion_view_model.dart';
import '../../usuario/configuracion_view_model.dart';
import '../../usuario/disparo_rapido.dart';
import '../../usuario/estado_alerta_view_model.dart';
import '../../usuario/historial_usuario_view_model.dart';
import '../../usuario/inicio_view_model.dart';

class FabricaViewModels {
  FabricaViewModels({
    required this.sesion,
    required this.alertasUsuario,
    required this.alertasGuardia,
    required this.admin,
    required this.config,
    required this.disparoRapido,
    required this.camara,
    required this.ubicacion,
    required this.brujula,
    required this.centroPorDefecto,
    this.seguimientoGuardia,
    AbridorEnlaces? enlaces,
    ProveedorRuta? rutas,
    NotificacionesAlerta? notificaciones,
    RegistroAvisosAbiertos? abiertos,
    AvisosPush? avisosPush,
    this.cuentasDemo = const [],
    this.contrasenaDemo = '',
    DateTime Function()? reloj,
  })  : reloj = reloj ?? DateTime.now,
        rutas = rutas ?? const RutaLineaRecta(),
        enlaces = enlaces ?? AbridorEnlacesSimulado(),
        notificaciones = notificaciones ?? const NotificacionesAlertaApagadas(),
        abiertos = abiertos ?? RegistroAvisosAbiertos(),
        avisosPush = avisosPush ?? const AvisosPushApagados();

  final SesionViewModel sesion;
  final AlertaUsuarioRepository alertasUsuario;
  final AlertaGuardiaRepository alertasGuardia;
  final AdminRepository admin;
  final Configuracion config;
  final DateTime Function() reloj;

  /// U-05: el servicio que escucha el botón con la pantalla bloqueada.
  final DisparoRapido disparoRapido;

  /// U-06 · U-07: sensores del teléfono. Hoy los cumplen implementaciones
  /// simuladas; `main.dart` decide cuáles se enchufan.
  final Camara camara;
  final Ubicacion ubicacion;
  final Brujula brujula;

  /// Centro de cobertura para guardias que aún no tienen zona (A-03).
  final PuntoGeo centroPorDefecto;

  /// CR-F03: GPS real del guardia; `null` en la demo (ahí lo mueve "Simular acercamiento").
  final SeguimientoGuardia? seguimientoGuardia;

  /// CR-F04: abre la ruta en Google Maps (url_launcher en el teléfono).
  final AbridorEnlaces enlaces;

  /// G-06: línea recta por defecto; OSRM solo si main.dart lo configura.
  final ProveedorRuta rutas;

  /// G-02: notificaciones locales y el registro compartido de avisos ya abiertos.
  final NotificacionesAlerta notificaciones;
  final RegistroAvisosAbiertos abiertos;
  final AvisosPush avisosPush;

  /// Solo en demo: cuentas que el login ofrece rellenar.
  final List<(String, String)> cuentasDemo;
  final String contrasenaDemo;

  // ── Auth ──
  LoginViewModel login() => LoginViewModel(
        sesion,
        cuentasDemo: config.modoDemo ? cuentasDemo : const [],
        contrasenaDemo: contrasenaDemo,
      );
  RegistroViewModel registro() => RegistroViewModel(sesion);

  // ── Usuario protegido ──
  InicioViewModel inicio() => InicioViewModel(
        alertasUsuario,
        sesion,
        config: config,
        camara: camara,
        ubicacion: ubicacion,
        brujula: brujula,
        reloj: reloj,
      );
  EstadoAlertaViewModel estadoAlerta() => EstadoAlertaViewModel(alertasUsuario);
  ConfiguracionViewModel configuracion() => ConfiguracionViewModel(sesion, disparoRapido);
  HistorialUsuarioViewModel historialUsuario() => HistorialUsuarioViewModel(alertasUsuario, reloj: reloj);

  // ── Guardia ──
  InicioGuardiaViewModel inicioGuardia() => InicioGuardiaViewModel(alertasGuardia, sesion, reloj: reloj);
  ListadoAlertasViewModel listadoAlertas() => ListadoAlertasViewModel(
        alertasGuardia,
        sesion,
        notificaciones: notificaciones,
        abiertos: abiertos,
        push: avisosPush,
        reloj: reloj,
      );
  AlertaEntranteViewModel alertaEntrante(String id) => AlertaEntranteViewModel(alertasGuardia, id, reloj: reloj);
  DetalleAlertaViewModel detalleAlerta(String id) => DetalleAlertaViewModel(
        alertasGuardia,
        id,
        config: config,
        notificaciones: notificaciones,
        reloj: reloj,
      );
  NavegacionViewModel navegacion(String id) =>
      NavegacionViewModel(alertasGuardia, id, config: config, seguimiento: seguimientoGuardia, enlaces: enlaces, rutas: rutas, reloj: reloj);
  HistorialGuardiaViewModel historialGuardia() => HistorialGuardiaViewModel(alertasGuardia, reloj: reloj);

  // ── Administrador ──
  PanelViewModel panel() => PanelViewModel(admin, sesion, reloj: reloj);
  GuardiasViewModel guardias() => GuardiasViewModel(admin, reloj: reloj);
  EditarGuardiaViewModel editarGuardia({String? id}) => EditarGuardiaViewModel(admin, guardiaId: id);
  CoberturaGuardiaViewModel coberturaGuardia(String id) =>
      CoberturaGuardiaViewModel(admin, id, config: config, centroPorDefecto: centroPorDefecto);
  MetricasGuardiaViewModel metricasGuardia(String id) => MetricasGuardiaViewModel(admin, id, reloj: reloj);
  EscaladasViewModel escaladas() => EscaladasViewModel(admin, reloj: reloj);
  DetalleEscaladaViewModel detalleEscalada(String id) => DetalleEscaladaViewModel(admin, id);
  HistorialViewModel historial() => HistorialViewModel(admin, reloj: reloj);
  DetalleAlertaAdminViewModel detalleAlertaAdmin(String id) => DetalleAlertaAdminViewModel(admin, id, reloj: reloj);
}
