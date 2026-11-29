// RAÍZ DE COMPOSICIÓN — SafeLink en tres capas + MVVM
//
// Este archivo es el ÚNICO lugar que conoce las implementaciones concretas.
// "¿Qué hay que editar para pasar de memoria a la nube?" → la línea `usarNube`.
// Nada más: los ViewModels y las Views solo conocen los contratos.
//
// Regla de dependencias: presentacion → datos → dominio (dominio no depende de nadie).

import 'dart:async' show unawaited;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint, kIsWeb, kProfileMode, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'datos/abridor_enlaces.dart';
import 'datos/abridor_enlaces_real.dart';
import 'datos/admin_repository.dart';
import 'datos/alerta_guardia_repository.dart';
import 'datos/alerta_usuario_repository.dart';
import 'datos/almacen_tokens.dart';
import 'datos/auth_repository.dart';
import 'datos/avisos_push.dart';
import 'datos/avisos_push_fcm.dart';
import 'datos/cliente_api.dart';
import 'datos/datos_semilla.dart';
import 'datos/http_safelink_service.dart';
import 'datos/memoria_admin_repository.dart';
import 'datos/memoria_alerta_guardia_repository.dart';
import 'datos/memoria_alerta_usuario_repository.dart';
import 'datos/memoria_auth_repository.dart';
import 'datos/dispositivo_sesion_guardada.dart';
import 'datos/memoria_base_datos.dart';
import 'datos/memoria_sesion_guardada.dart';
import 'datos/nube_admin_repository.dart';
import 'datos/nube_alerta_guardia_repository.dart';
import 'datos/nube_alerta_usuario_repository.dart';
import 'datos/nube_auth_repository.dart';
import 'datos/notificaciones_alerta.dart';
import 'datos/notificaciones_alerta_locales.dart';
import 'datos/pantalla_bloqueo.dart';
import 'datos/permisos_sistema.dart';
import 'datos/permisos_sistema_real.dart';
import 'datos/proveedor_ruta.dart';
import 'datos/proveedor_ruta_osrm.dart';
import 'datos/safelink_service.dart';
import 'datos/sensores.dart';
import 'datos/sensores_reales.dart';
import 'datos/sensores_simulados.dart';
import 'datos/servicio_disparo_rapido.dart';
import 'datos/servicio_disparo_rapido_nativo.dart';
import 'datos/servicio_disparo_rapido_simulado.dart';
import 'datos/sesion_guardada.dart';
import 'datos/url_api.dart';
import 'dominio/config_mapa.dart';
import 'dominio/configuracion.dart';
import 'presentacion/comun/rutas/app_router.dart';
import 'presentacion/comun/rutas/app_routes.dart';
import 'presentacion/comun/rutas/apertura_pendiente.dart';
import 'presentacion/comun/rutas/fabrica_view_models.dart';
import 'presentacion/comun/tema/theme.dart';
import 'presentacion/comun/widgets/ambiente_mapa.dart';
import 'presentacion/guardia/alarma_bloqueo.dart';
import 'presentacion/guardia/coordinador_avisos.dart';
import 'presentacion/guardia/registro_dispositivo.dart';
import 'presentacion/guardia/seguimiento_guardia.dart';
import 'presentacion/guardia/widgets/capa_alarma_bloqueo.dart';
import 'presentacion/sesion/sesion_view_model.dart';
import 'presentacion/usuario/captura_evidencia.dart';
import 'presentacion/usuario/disparo_rapido.dart';
import 'presentacion/usuario/seguimiento_ubicacion.dart';

/// URL base de la API real, p. ej. `--dart-define=API_URL=http://127.0.0.1:3000/api/v1`.
/// Vacía (por defecto) = sin backend real.
const urlApi = String.fromEnvironment('API_URL');

/// Por defecto la app corre en memoria. Con `--dart-define=API_URL=...` usa el
/// backend real (HttpSafeLinkService); con `--dart-define=USAR_NUBE=true` (o
/// cambiando esta línea a true) usa el servicio simulado de la nube.
const usarNube = bool.fromEnvironment('USAR_NUBE') || urlApi != '';

/// Solo con `usarNube = true`: probabilidad de que falle cada petición (0.0–1.0).
const tasaFallo = 0.0;

/// D58: `MAPA=simulado` deja el dibujo; con teselas, la URL y la atribución se configuran
/// con `--dart-define`. En el teléfono y en web, sin URL, se usan las teselas públicas de OSM.
const modoMapa = String.fromEnvironment('MAPA');
const urlTeselasMapa = String.fromEnvironment('MAPA_TESELAS_URL');
const atribucionMapa = String.fromEnvironment('MAPA_ATRIBUCION');

/// D59: vacía o sin https deja la línea recta; con una URL https se usa OSRM.
const urlOsrm = String.fromEnvironment('RUTA_OSRM_URL');

/// ¿Esto corre en un teléfono? Solo ahí existen cámara, GPS y permisos del sistema; en web,
/// escritorio y pruebas se usan los simulados y la demo sigue funcionando igual.
bool get enTelefono => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

/// G-02: la notificación local de primer plano usa el mismo tope de aceptación que la app
/// (`minutosAceptacion`, C-L02-3). El isolate de segundo plano no tiene `Configuracion` y
/// usa el valor por defecto.
NotificacionesAlerta notificacionesDeAvisos({
  required bool conAvisosNativos,
  required PantallaBloqueo bloqueo,
  required Configuracion config,
}) =>
    conAvisosNativos
        ? NotificacionesAlertaLocales(bloqueo: bloqueo, minutosAceptacion: config.minutosAceptacion)
        : const NotificacionesAlertaApagadas();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // En release/profile solo se acepta https://; si no, se queda en modo memoria.
  final urlSegura = urlApiPermitida(urlApi, esRelease: kReleaseMode || kProfileMode);
  if (urlApi.isNotEmpty && !urlSegura) {
    debugPrint('API_URL ignorada: en release/profile debe empezar con https://. Se usa el modo simulado.');
  }
  final conAvisosNativos = enTelefono && Platform.isAndroid;
  const configuracion = Configuracion.porDefecto;
  final pantallaBloqueo = conAvisosNativos ? PantallaBloqueoCanal() : const PantallaBloqueoApagada();
  final notificaciones = notificacionesDeAvisos(
    conAvisosNativos: conAvisosNativos,
    bloqueo: pantallaBloqueo,
    config: configuracion,
  );
  // G-02 (DEC-09): la ruta visible se publica para decidir si el aviso se muestra.
  final rutaActual = ValueNotifier<String>(AppRoutes.login);
  final dependencias = Dependencias.crear(
    usarNube: urlApi.isNotEmpty ? urlSegura : usarNube,
    tasaFallo: tasaFallo,
    config: configuracion,
    urlApi: urlSegura ? urlApi : '',
    sesionGuardada: DispositivoSesionGuardada(),
    almacenTokens: DispositivoAlmacenTokens(),
    // G-02 (D56): push solo en Android. Sin `google-services.json`, AvisosPushFcm devuelve
    // la versión apagada y la app sigue funcionando con el SSE.
    avisosPush: conAvisosNativos
        ? await AvisosPushFcm.crear()
        : const AvisosPushApagados(),
    notificaciones: notificaciones,
    pantallaBloqueo: pantallaBloqueo,
    rutaActual: rutaActual,
    // U-05: en Android las pulsaciones llegan del servicio de accesibilidad real, que
    // funciona con la pantalla bloqueada. En las demás plataformas (y en las pruebas)
    // se queda el simulado: null significa "usa el de siempre".
    servicioDisparoRapido:
        ServicioDisparoRapidoNativo.disponible ? ServicioDisparoRapidoNativo() : null,
    vibrador: ServicioDisparoRapidoNativo.disponible ? const VibradorNativo() : null,
    // U-06 · U-07: cámara, GPS y rumbo reales en el teléfono; simulados en el resto.
    camara: enTelefono ? CamaraReal() : null,
    ubicacion: enTelefono ? UbicacionReal() : null,
    brujula: enTelefono ? BrujulaReal() : null,
    // U-01 · U-02: los permisos se los pide al sistema al tocar "Continuar".
    permisos: enTelefono ? const PermisosSistemaReal() : null,
    // G-06 (CR-F04): "Abrir en Google Maps" con url_launcher en el teléfono.
    enlaces: enTelefono ? const AbridorEnlacesReal() : null,
    // D58: teselas reales en el teléfono y en web; el escritorio sigue con el dibujo (DEC-12 A).
    configMapa: ConfigMapa.desdeEntorno(
      modo: modoMapa,
      url: urlTeselasMapa,
      atribucion: atribucionMapa,
      plataformaConMapa: enTelefono || kIsWeb,
    ),
    // D59: la ruta por calles es opcional y solo con un servidor https propio.
    rutas: urlOsrm.startsWith('https://')
        ? ProveedorRutaOsrm(base: Uri.parse(urlOsrm))
        : const RutaLineaRecta(),
  );
  // U-02: si quedó una sesión abierta, se entra directo sin pasar por el login.
  await dependencias.sesion.restaurar();
  // G-02 (R1): el router existe antes de iniciar los avisos, para publicar la ruta visible.
  final router = crearRouter(dependencias.sesion, dependencias.fabrica);
  void actualizarRutaVisible() {
    final ruta = router.routerDelegate.currentConfiguration.uri.path;
    if (dependencias.rutaActual.value != ruta) dependencias.rutaActual.value = ruta;
  }
  router.routerDelegate.addListener(actualizarRutaVisible);
  actualizarRutaVisible();
  // G-02 (R1 y auditoría C): antes de runApp, con un límite de 3 s.
  await iniciarAvisosAlArrancar(dependencias.coordinadorAvisos);
  runApp(SafeLinkApp(dependencias: dependencias, router: router));
}

/// Los cuatro contratos ya armados, más la fábrica de ViewModels.
class Dependencias {
  Dependencias({
    required this.auth,
    required this.alertasUsuario,
    required this.alertasGuardia,
    required this.admin,
    this.config = Configuracion.porDefecto,
    this.configMapa = ConfigMapa.simulada,
    this.rutas = const RutaLineaRecta(),
    NotificacionesAlerta? notificaciones,
    PantallaBloqueo? pantallaBloqueo,
    ValueNotifier<String>? rutaActual,
    SesionGuardada? sesionGuardada,
    Camara? camara,
    Ubicacion? ubicacion,
    Brujula? brujula,
    ServicioDisparoRapido? servicioDisparoRapido,
    Vibrador? vibrador,
    PermisosSistema? permisos,
    AbridorEnlaces? enlaces,
    AvisosPush? avisosPush,
    void Function()? iniciarSimulaciones,
  })  : sesionGuardada = sesionGuardada ?? MemoriaSesionGuardada(),
        notificaciones = notificaciones ?? const NotificacionesAlertaApagadas(),
        pantallaBloqueo = pantallaBloqueo ?? const PantallaBloqueoApagada(),
        rutaActual = rutaActual ?? ValueNotifier<String>(AppRoutes.login),
        enlaces = enlaces ?? AbridorEnlacesSimulado(),
        avisosPush = avisosPush ?? const AvisosPushApagados(),
        camara = camara ?? CamaraSimulada(),
        ubicacion = ubicacion ?? UbicacionSimulada(inicial: DatosSemilla.ubicacionDispositivoUsuario),
        brujula = brujula ?? BrujulaSimulada(),
        servicioDisparoRapido = servicioDisparoRapido ?? ServicioDisparoRapidoSimulado(),
        vibrador = vibrador ?? VibradorSimulado(),
        permisos = permisos ?? const PermisosConcedidos(),
        iniciarSimulaciones = iniciarSimulaciones ?? _nada {
    sesion = SesionViewModel(auth, this.sesionGuardada, permisos: this.permisos);
    // G-02: la apertura y la alarma viven con la sesión; el coordinador las une con el push.
    apertura = AperturaPendiente();
    abiertos = RegistroAvisosAbiertos();
    alarma = AlarmaBloqueo(bloqueo: this.pantallaBloqueo, apertura: apertura);
    coordinadorAvisos = CoordinadorAvisos(
      push: this.avisosPush,
      notificaciones: this.notificaciones,
      apertura: apertura,
      sesion: sesion,
      abiertos: abiertos,
      bloqueo: this.pantallaBloqueo,
      alarma: alarma,
      rutaActual: this.rutaActual,
    );
    disparoRapido = DisparoRapido(
      servicio: this.servicioDisparoRapido,
      vibrador: this.vibrador,
      alertas: alertasUsuario,
      evidencia: CapturaEvidencia(camara: this.camara, ubicacion: this.ubicacion, brujula: this.brujula),
    );
    // U-05: el atajo tiene que volver a engancharse en CADA arranque, no solo cuando la
    // persona toca el interruptor. Si no, al reabrir la app (o al reiniciarla Android con el
    // teléfono bloqueado) el servicio nativo sigue filtrando teclas pero nadie las escucha
    // en Flutter, así que el doble clic no crea ninguna alerta y nada lo avisa.
    sesion.addListener(_sincronizarDisparoRapido);
    // U-07: la ubicación viaja mientras la alerta esté activa, sin depender
    // de qué pantalla tenga el usuario abierta.
    final intervaloUbicacion = Duration(seconds: config.segundosActualizacionUbicacion);
    seguimiento = SeguimientoUbicacion(
      alertas: alertasUsuario,
      ubicacion: this.ubicacion,
      sesion: sesion,
      intervalo: intervaloUbicacion,
    );
    // CR-F02: con la API real el guardia manda su GPS; en la demo lo mueve "Simular acercamiento".
    seguimientoGuardia = config.modoDemo
        ? null
        : SeguimientoGuardia(
            alertas: alertasGuardia,
            ubicacion: this.ubicacion,
            sesion: sesion,
            intervalo: intervaloUbicacion,
          );
    // G-02 (D56): el token del teléfono se registra solo con la API real.
    registroDispositivo = config.modoDemo
        ? null
        : RegistroDispositivo(
            push: this.avisosPush,
            alertas: alertasGuardia,
            sesion: sesion,
            // G-02 (DEC-06): los permisos se piden una vez por sesión de guardia y su
            // resultado no bloquea el registro del token.
            antesDeRegistrar: () => this.notificaciones.pedirPermisos(),
          );
    fabrica = FabricaViewModels(
      sesion: sesion,
      alertasUsuario: alertasUsuario,
      alertasGuardia: alertasGuardia,
      admin: admin,
      config: config,
      disparoRapido: disparoRapido,
      camara: this.camara,
      ubicacion: this.ubicacion,
      brujula: this.brujula,
      centroPorDefecto: DatosSemilla.centroEmilianoZapata,
      seguimientoGuardia: seguimientoGuardia,
      enlaces: this.enlaces,
      rutas: rutas,
      notificaciones: this.notificaciones,
      abiertos: abiertos,
      avisosPush: this.avisosPush,
      cuentasDemo: DatosSemilla.cuentasDemo,
      contrasenaDemo: DatosSemilla.contrasena,
    );
  }

  /// Arma memoria o nube. Las simulaciones de tiempo real (alertas nuevas,
  /// escalamiento) se arrancan desde [SafeLinkApp], nunca en las pruebas.
  factory Dependencias.crear({
    required bool usarNube,
    double tasaFallo = 0.0,
    Configuracion config = Configuracion.porDefecto,
    ConfigMapa configMapa = ConfigMapa.simulada,
    ProveedorRuta rutas = const RutaLineaRecta(),
    NotificacionesAlerta? notificaciones,
    PantallaBloqueo? pantallaBloqueo,
    ValueNotifier<String>? rutaActual,
    SesionGuardada? sesionGuardada,
    String urlApi = '',
    AlmacenTokens? almacenTokens,
    ServicioDisparoRapido? servicioDisparoRapido,
    Vibrador? vibrador,
    Camara? camara,
    Ubicacion? ubicacion,
    Brujula? brujula,
    PermisosSistema? permisos,
    AbridorEnlaces? enlaces,
    AvisosPush? avisosPush,
  }) {
    if (usarNube) {
      // Con URL de API: cliente HTTP real; sin ella: servicio simulado en memoria.
      // CR-F01: con la API real no hay cuentas de prueba ni botones "Simular …".
      if (urlApi.isNotEmpty) config = config.conModoDemo(false);
      final SafeLinkService? simulado = urlApi.isEmpty
          ? SafeLinkService(servidor: MemoriaBaseDatos(config: config, latencia: Duration.zero), tasaFallo: tasaFallo)
          : null;
      final ClienteApi servicio = simulado ?? HttpSafeLinkService(urlBase: urlApi, almacen: almacenTokens);
      return Dependencias(
        auth: NubeAuthRepository(servicio),
        alertasUsuario: NubeAlertaUsuarioRepository(servicio),
        alertasGuardia: NubeAlertaGuardiaRepository(servicio),
        admin: NubeAdminRepository(servicio),
        config: config,
        configMapa: configMapa,
        rutas: rutas,
        notificaciones: notificaciones,
        pantallaBloqueo: pantallaBloqueo,
        rutaActual: rutaActual,
        sesionGuardada: sesionGuardada,
        servicioDisparoRapido: servicioDisparoRapido,
        vibrador: vibrador,
        camara: camara,
        ubicacion: ubicacion,
        brujula: brujula,
        permisos: permisos,
        enlaces: enlaces,
        avisosPush: avisosPush,
        iniciarSimulaciones: simulado?.iniciarSimulaciones,
      );
    }
    final db = MemoriaBaseDatos(config: config);
    return Dependencias(
      auth: MemoriaAuthRepository(db),
      alertasUsuario: MemoriaAlertaUsuarioRepository(db),
      alertasGuardia: MemoriaAlertaGuardiaRepository(db),
      admin: MemoriaAdminRepository(db),
      config: config,
      configMapa: configMapa,
      rutas: rutas,
      notificaciones: notificaciones,
      pantallaBloqueo: pantallaBloqueo,
      rutaActual: rutaActual,
      sesionGuardada: sesionGuardada,
      servicioDisparoRapido: servicioDisparoRapido,
      vibrador: vibrador,
      camara: camara,
      ubicacion: ubicacion,
      brujula: brujula,
      permisos: permisos,
      enlaces: enlaces,
      avisosPush: avisosPush,
      iniciarSimulaciones: db.iniciarSimulaciones,
    );
  }

  final AuthRepository auth;
  final AlertaUsuarioRepository alertasUsuario;
  final AlertaGuardiaRepository alertasGuardia;
  final AdminRepository admin;
  final Configuracion config;

  /// D58: teselas reales o dibujo simulado. UI-01 lo publica en el árbol para los mapas.
  final ConfigMapa configMapa;

  /// D59: cálculo de la ruta; por defecto la línea recta, sin red.
  final ProveedorRuta rutas;

  /// G-02: notificaciones locales (reales en Android, apagadas en el resto).
  final NotificacionesAlerta notificaciones;

  /// G-02: bloqueo, pantalla completa y batería (canal nativo en Android).
  final PantallaBloqueo pantallaBloqueo;

  /// G-02 (DEC-09): ruta visible, sin query, para decidir si se publica un aviso.
  final ValueNotifier<String> rutaActual;

  late final AperturaPendiente apertura;
  late final RegistroAvisosAbiertos abiertos;
  late final AlarmaBloqueo alarma;
  late final CoordinadorAvisos coordinadorAvisos;
  final SesionGuardada sesionGuardada;

  /// U-06 · U-07: sensores. Hoy simulados; al enchufar los plugins reales
  /// solo cambian estas tres líneas.
  final Camara camara;
  final Ubicacion ubicacion;
  final Brujula brujula;

  /// U-01 · U-02: los permisos del sistema. Reales en el teléfono, concedidos en la demo.
  final PermisosSistema permisos;

  /// G-06 (CR-F04): abre la ruta en Google Maps. Real en el teléfono, simulado en el resto.
  final AbridorEnlaces enlaces;

  /// G-02 (D56): push del guardia. Real en Android con Firebase; apagado en el resto.
  final AvisosPush avisosPush;

  /// U-05: servicio en segundo plano y vibración. En Android son los reales
  /// (`ServicioDisparoRapidoNativo` y `VibradorNativo`); en el resto, simulados.
  final ServicioDisparoRapido servicioDisparoRapido;
  final Vibrador vibrador;
  late final DisparoRapido disparoRapido;

  /// U-07: transmisión de la ubicación mientras dura la alerta.
  late final SeguimientoUbicacion seguimiento;

  /// CR-F02: transmisión del GPS del guardia. Solo existe con la API real.
  late final SeguimientoGuardia? seguimientoGuardia;

  /// G-02 (D56): registro del token de push. Solo existe con la API real.
  late final RegistroDispositivo? registroDispositivo;
  final void Function() iniciarSimulaciones;
  late final SesionViewModel sesion;
  late final FabricaViewModels fabrica;

  /// Pone el servicio de disparo rápido de acuerdo con la preferencia de quien esté en
  /// sesión: encendido si lo tenía activado, apagado al cerrar sesión. Las dos llamadas son
  /// idempotentes, así que repetirlas no hace nada.
  void _sincronizarDisparoRapido() {
    final debeEstarActivo = sesion.usuario?.dobleClicVolumenActivo ?? false;
    if (debeEstarActivo && !disparoRapido.activo) {
      unawaited(disparoRapido.activar());
    } else if (!debeEstarActivo && disparoRapido.activo) {
      unawaited(disparoRapido.desactivar());
    }
  }

  static void _nada() {}
}

class SafeLinkApp extends StatefulWidget {
  const SafeLinkApp({super.key, required this.dependencias, this.router, this.simular = true});
  final Dependencias dependencias;

  /// G-02 (R1): main.dart lo crea antes de iniciar los avisos para publicar la ruta visible.
  final GoRouter? router;

  /// `false` en pruebas de interfaz: sin timers de fondo.
  final bool simular;

  @override
  State<SafeLinkApp> createState() => _SafeLinkAppState();
}

class _SafeLinkAppState extends State<SafeLinkApp> {
  late final GoRouter _router =
      widget.router ?? crearRouter(widget.dependencias.sesion, widget.dependencias.fabrica);
  late final AppLifecycleListener _ciclo;
  bool _aperturaProgramada = false;

  @override
  void initState() {
    super.initState();
    widget.dependencias.seguimiento.iniciar(); // U-07
    widget.dependencias.seguimientoGuardia?.iniciar(); // CR-F02
    widget.dependencias.registroDispositivo?.iniciar(); // G-02 (D56)
    widget.dependencias.apertura.addListener(_programarApertura);
    widget.dependencias.sesion.addListener(_programarApertura);
    widget.dependencias.alarma.addListener(_programarApertura);
    _ciclo = AppLifecycleListener(
      onResume: () => unawaited(widget.dependencias.alarma.revisarAlVolver()),
    );
    _programarApertura();
    if (widget.simular) widget.dependencias.iniciarSimulaciones();
  }

  /// C-L02-5, ejecución: primero frames de go_router, después el listado y el detalle.
  void _programarApertura() {
    if (_aperturaProgramada) return;
    final id = widget.dependencias.apertura.alertaId;
    if (id == null) return;
    final usuario = widget.dependencias.sesion.usuario;
    if (ResolverApertura.debeDescartar(usuario)) {
      widget.dependencias.apertura.tomar();
      return;
    }
    final destino = ResolverApertura.destino(
      usuario: usuario,
      bloqueado: widget.dependencias.alarma.activa,
      alertaId: id,
    );
    if (destino == null) return;
    _aperturaProgramada = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _aperturaProgramada = false;
      if (!mounted) return;
      final idActual = widget.dependencias.apertura.alertaId;
      if (idActual == null) return;
      final usuarioActual = widget.dependencias.sesion.usuario;
      final destinoActual = ResolverApertura.destino(
        usuario: usuarioActual,
        bloqueado: widget.dependencias.alarma.activa,
        alertaId: idActual,
      );
      if (destinoActual == null) return;
      widget.dependencias.apertura.tomar();
      _router.go(AppRoutes.guardAlerts);
      // Otro frame para que "atrás" vuelva al listado, no al login.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _router.push(destinoActual);
      });
    });
  }

  @override
  void dispose() {
    _ciclo.dispose();
    widget.dependencias.apertura.removeListener(_programarApertura);
    widget.dependencias.sesion.removeListener(_programarApertura);
    widget.dependencias.alarma.removeListener(_programarApertura);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AmbienteMapa(
      config: widget.dependencias.configMapa,
      child: MaterialApp.router(
        title: 'SafeLink',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        locale: const Locale('es', 'MX'),
        supportedLocales: const [Locale('es', 'MX'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => AlarmaBloqueoScope(
          alarma: widget.dependencias.alarma,
          child: CapaAlarmaBloqueo(
            alarma: widget.dependencias.alarma,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        routerConfig: _router,
      ),
    );
  }
}
