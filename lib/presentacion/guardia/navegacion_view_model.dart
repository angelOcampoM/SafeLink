// CAPA: PRESENTACIÓN — ViewModel
// G-06 Ruta hacia el usuario · G-07 Registro de llegada · Esperando confirmación
// Escucha la alerta asignada, guarda la ubicación del guardia y pregunta a
// ReglaGeocerca si "Llegué" está permitido. No importa material.dart.
// G-06: expone la escena del mapa, calcula la ruta y detiene el seguimiento al terminar.
// Con la API real la posición sale del GPS ([SeguimientoGuardia], CR-F03); en la
// demo sale del perfil y la mueve "Simular acercamiento".
// "Abrir en Google Maps" (CR-F04) pasa por [AbridorEnlaces]; aquí solo se arma la dirección.

import 'dart:async';

import '../../datos/abridor_enlaces.dart';
import '../../datos/alerta_guardia_repository.dart';
import '../../datos/proveedor_ruta.dart';
import '../../dominio/dominio.dart';
import '../comun/estado_vista.dart';
import '../comun/formato.dart';
import '../comun/view_model.dart';
import 'seguimiento_guardia.dart';

class NavegacionViewModel extends ViewModel {
  NavegacionViewModel(
    this._alertas,
    this.alertaId, {
    required this.config,
    SeguimientoGuardia? seguimiento,
    AbridorEnlaces? enlaces,
    ProveedorRuta? rutas,
    DateTime Function()? reloj,
  })  : _seguimiento = seguimiento,
        _enlaces = enlaces ?? AbridorEnlacesSimulado(),
        _rutas = rutas ?? const RutaLineaRecta(),
        _reloj = reloj ?? DateTime.now;

  /// Cada cuánto se mueve un extremo para volver a pedir la ruta por red.
  static const metrosUmbralRuta = 25.0;

  /// Aun con un movimiento pequeño, la ruta por red se refresca a los 15 s.
  static const esperaUmbralRuta = Duration(seconds: 15);

  final AlertaGuardiaRepository _alertas;
  final String alertaId;
  final Configuracion config;

  /// GPS real del guardia; `null` en la demo.
  final SeguimientoGuardia? _seguimiento;
  StreamSubscription<PuntoGeo>? _subPosicion;

  /// CR-F04: abre la ruta en Google Maps.
  final AbridorEnlaces _enlaces;

  /// G-06: línea recta por defecto; con RUTA_OSRM_URL, ruta por calles.
  final ProveedorRuta _rutas;

  /// Para probar el umbral de 15 s sin depender del reloj real.
  final DateTime Function() _reloj;

  EstadoVista<Alerta> estado = const Cargando();
  PuntoGeo? miUbicacion;
  bool llegando = false;
  String? mensaje;

  /// G-06: `true` cuando la alerta llegó a un estado terminal y ya no se escucha nada.
  bool _seguimientoDetenido = false;
  bool get seguimientoDetenido => _seguimientoDetenido;

  /// G-06: ruta entre el guardia y el usuario. `null` mientras falte un extremo.
  RutaCalculada? _ruta;
  RutaCalculada? get ruta => _ruta;

  PuntoGeo? _origenCalculado;
  PuntoGeo? _destinoCalculado;
  DateTime? _calculadoEn;
  bool _calculandoRuta = false;
  bool _rutasDetenidas = false;
  int _solicitudRuta = 0;
  PuntoGeo? _origenPendiente;
  PuntoGeo? _destinoPendiente;
  bool _hayPendienteRuta = false;
  Timer? _temporizadorRuta;

  StreamSubscription<Alerta>? _sub;

  Alerta? get alerta => estado.datos;
  bool get modoDemo => config.modoDemo;
  int get radio => config.radioGeocercaMetros;

  /// G-06: la escena del mapa. `null` mientras la alerta no ha llegado.
  EscenaMapa? get escena {
    final a = alerta;
    if (a == null) return null;
    final usuario = a.ubicacion;
    final yo = miUbicacion;
    return EscenaMapa(
      puntos: [
        if (usuario != null) PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: a.rumbo),
        if (yo != null) PuntoMapa(posicion: yo, tipo: TipoPuntoMapa.guardia),
      ],
      ruta: ruta,
      radioGeocercaMetros: radio,
      faltaUbicacionUsuario: usuario == null,
      faltaUbicacionGuardia: yo == null,
    );
  }

  double? get distancia {
    final a = alerta?.ubicacion;
    final yo = miUbicacion;
    return a == null || yo == null ? null : ReglaGeocerca.distanciaMetros(yo, a);
  }

  bool get dentroDeGeocerca => ReglaGeocerca.validarLlegada(miUbicacion, alerta?.ubicacion, radio) == null;

  double get metrosRestantes {
    final a = alerta?.ubicacion;
    final yo = miUbicacion;
    return a == null || yo == null ? double.infinity : ReglaGeocerca.metrosRestantes(yo, a, radio);
  }

  /// G-06: tiempo estimado de llegada, con la misma regla que ve el usuario (U-08).
  int? get segundosEstimados {
    final d = distancia;
    return d == null ? null : ReglaEta.segundos(distanciaMetros: d, metrosPorMinutoGuardia: config.metrosPorMinutoGuardia);
  }

  /// G-06: ruta en Google Maps hacia el punto de la alerta. Sin origen: Maps usa el GPS del
  /// teléfono, que es más fresco que el último que tenemos aquí.
  static Uri urlRuta(PuntoGeo destino) => Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': '${destino.lat},${destino.lng}',
      });

  /// G-07: solo con la alerta en atención y dentro de la geocerca.
  bool get puedeMarcarLlegada => alerta?.estado == EstadoAlerta.enAtencion && dentroDeGeocerca && !llegando;

  Future<void> iniciar() async {
    if (_seguimientoDetenido) return; // G-06: la alerta ya terminó; no se vuelve a escuchar
    estado = const Cargando();
    notifyListeners();
    try {
      miUbicacion = (await _alertas.obtenerMiPerfil()).perfil.ultimaUbicacion;
    } catch (e) {
      estado = ErrorVista(ViewModel.mensajeDe(e));
      notifyListeners();
      return;
    }
    if (desechado) return; // se salió de la pantalla mientras cargaba: nada que escuchar
    // Con GPS real manda lo último que leyó el sensor; el perfil queda de respaldo
    // mientras llega la primera lectura.
    final gps = _seguimiento;
    if (gps != null) {
      miUbicacion = gps.ultimaPosicion ?? miUbicacion;
      _subPosicion?.cancel();
      _subPosicion = gps.posiciones.listen((p) {
        miUbicacion = p;
        _programarRuta();
        notifyListeners();
      });
    }
    _sub?.cancel();
    _sub = _alertas.escucharAlerta(alertaId).listen(
      (a) {
        estado = Listo(a);
        if (!a.estado.activa) {
          // G-06 criterio 5: la alerta terminó; se deja de seguir al usuario y al guardia.
          _detenerSeguimiento(tambienAlerta: true);
        } else if (a.estado == EstadoAlerta.guardiaEnLugar) {
          // El guardia ya llegó: el GPS deja de importar, pero el SSE sigue para ver el cierre.
          _detenerSeguimiento(tambienAlerta: false);
          _programarRuta(); // la ubicación del usuario todavía puede cambiar
        } else {
          _programarRuta();
          notifyListeners();
        }
      },
      onError: (Object e) {
        // Un error del SSE no da la alerta por terminada: se puede reintentar.
        estado = ErrorVista(ViewModel.mensajeDe(e));
        notifyListeners();
      },
    );
  }

  /// G-06 criterio 5: deja de escuchar. `SeguimientoGuardia` no se toca: vive con la sesión (D54).
  void _detenerSeguimiento({required bool tambienAlerta}) {
    _subPosicion?.cancel();
    _subPosicion = null;
    if (tambienAlerta) {
      _sub?.cancel();
      _sub = null;
      _seguimientoDetenido = true;
      _detenerRuta();
    }
    notifyListeners();
  }

  /// Solo en demo: avanza el 60 % de la distancia restante.
  Future<void> simularAcercamiento() async {
    if (!modoDemo) return; // con la API real mandaría una posición falsa al servidor
    final destino = alerta?.ubicacion;
    final yo = miUbicacion;
    if (destino == null || yo == null) return;
    final siguiente = ReglaGeocerca.avanzar(yo, destino, 0.6);
    try {
      await _alertas.actualizarMiUbicacion(siguiente);
      miUbicacion = siguiente;
    } catch (e) {
      mensaje = ViewModel.mensajeDe(e);
    }
    _programarRuta();
    notifyListeners();
  }

  /// CR-F04: abre la ruta hacia la posición más reciente del usuario.
  Future<void> abrirEnGoogleMaps() async {
    final destino = alerta?.ubicacion;
    if (destino == null) {
      mensaje = 'Aún no hay ubicación del usuario para trazar la ruta';
    } else if (!await _enlaces.abrir(urlRuta(destino))) {
      mensaje = 'No se pudo abrir Google Maps. Revisa que esté instalado.';
    }
    if (mensaje != null) notifyListeners();
  }

  Future<void> marcarLlegada() async {
    final motivo = ReglaGeocerca.validarLlegada(miUbicacion, alerta?.ubicacion, radio);
    if (motivo != null || alerta?.estado != EstadoAlerta.enAtencion) {
      mensaje = motivo ?? 'Esta alerta ya no está en atención';
      notifyListeners();
      return;
    }
    llegando = true;
    notifyListeners();
    try {
      // El servidor valida la geocerca con la última posición que recibió, que puede ir
      // hasta un intervalo atrás del GPS: se le manda la de ahora antes de pedir la llegada.
      // Es un envío extra fuera del espaciado; el límite de la API admite 3 por ventana.
      final yo = miUbicacion;
      if (_seguimiento != null && yo != null) {
        try {
          await _alertas.actualizarMiUbicacion(yo);
        } on Object {
          // Si falla, la llegada se intenta igual con la última posición guardada.
        }
      }
      await _alertas.marcarLlegada(alertaId);
    } on FueraDeGeocercaError catch (e) {
      mensaje = '${e.mensaje}. Faltan ${Fmt.distance(e.metrosRestantes)}.';
    } catch (e) {
      mensaje = ViewModel.mensajeDe(e);
    } finally {
      llegando = false;
      notifyListeners();
    }
  }

  void consumirMensaje() => mensaje = null;

  /// G-06: decide si hay que pedir la ruta. Con la línea recta es en cada posición;
  /// con OSRM, solo al moverse 25 m o al pasar 15 s con algún extremo distinto.
  void _programarRuta() {
    if (_rutasDetenidas || desechado) return;
    final origen = miUbicacion;
    final destino = alerta?.ubicacion;
    if (origen == null || destino == null) {
      _temporizadorRuta?.cancel();
      _temporizadorRuta = null;
      _hayPendienteRuta = false;
      if (_ruta != null) {
        _ruta = null;
        notifyListeners();
      }
      return;
    }
    if (!_rutas.usaRed) {
      _calcularRuta(origen, destino);
      return;
    }
    if (_calculandoRuta) {
      // Un cálculo en vuelo a la vez: se guarda la última posición y se pide al terminar.
      _origenPendiente = origen;
      _destinoPendiente = destino;
      _hayPendienteRuta = true;
      _temporizadorRuta?.cancel();
      _temporizadorRuta = null;
      _mostrarLineaRecta(origen, destino);
      return;
    }
    if (_debeCalcular(origen, destino)) {
      _calcularRuta(origen, destino);
      return;
    }
    _programarTemporizador(origen, destino);
  }

  bool _debeCalcular(PuntoGeo origen, PuntoGeo destino) {
    final origenAnterior = _origenCalculado;
    final destinoAnterior = _destinoCalculado;
    final calculadoEn = _calculadoEn;
    if (_ruta == null || origenAnterior == null || destinoAnterior == null || calculadoEn == null) {
      return true;
    }
    if (_movimiento(origen, origenAnterior, destino, destinoAnterior) > metrosUmbralRuta) {
      return true;
    }
    if (origen == origenAnterior && destino == destinoAnterior) return false;
    return _reloj().difference(calculadoEn) >= esperaUmbralRuta;
  }

  double _movimiento(PuntoGeo origen, PuntoGeo origenAnterior, PuntoGeo destino, PuntoGeo destinoAnterior) {
    final delGuardia = ReglaGeocerca.distanciaMetros(origen, origenAnterior);
    final delUsuario = ReglaGeocerca.distanciaMetros(destino, destinoAnterior);
    return delGuardia > delUsuario ? delGuardia : delUsuario;
  }

  /// Si el movimiento es pequeño, no se pide nada hasta que se cumplan los 15 s.
  void _programarTemporizador(PuntoGeo origen, PuntoGeo destino) {
    if (origen == _origenCalculado && destino == _destinoCalculado) {
      _temporizadorRuta?.cancel();
      _temporizadorRuta = null;
      return;
    }
    final calculadoEn = _calculadoEn;
    if (calculadoEn == null) {
      _calcularRuta(origen, destino);
      return;
    }
    final restante = esperaUmbralRuta - _reloj().difference(calculadoEn);
    if (restante <= Duration.zero) {
      _calcularRuta(origen, destino);
      return;
    }
    _temporizadorRuta?.cancel();
    _temporizadorRuta = Timer(restante, () {
      _temporizadorRuta = null;
      _programarRuta();
    });
  }

  void _calcularRuta(PuntoGeo origen, PuntoGeo destino) {
    _temporizadorRuta?.cancel();
    _temporizadorRuta = null;
    _hayPendienteRuta = false;
    _calculandoRuta = true;
    final solicitud = ++_solicitudRuta;
    // Mientras se espera la ruta por calles, la pantalla muestra la línea recta actual.
    _mostrarLineaRecta(origen, destino);
    unawaited(_resolverRuta(solicitud, origen, destino));
  }

  Future<void> _resolverRuta(int solicitud, PuntoGeo origen, PuntoGeo destino) async {
    RutaCalculada resultado;
    try {
      resultado = await _rutas.calcular(origen, destino);
    } on Object {
      resultado = RutaCalculada.lineaRecta(origen, destino);
    }
    if (_rutasDetenidas || desechado || solicitud != _solicitudRuta) return;
    _calculandoRuta = false;
    _calculadoEn = _reloj();
    _origenCalculado = origen;
    _destinoCalculado = destino;
    if (_hayPendienteRuta) {
      final nuevoOrigen = _origenPendiente;
      final nuevoDestino = _destinoPendiente;
      _hayPendienteRuta = false;
      if (nuevoOrigen != null && nuevoDestino != null && (nuevoOrigen != origen || nuevoDestino != destino)) {
        // Llegó una posición más nueva: este resultado viejo no pisa la ruta actual.
        _calcularRuta(nuevoOrigen, nuevoDestino);
        return;
      }
    }
    if (_ruta != resultado) {
      _ruta = resultado;
      notifyListeners();
    }
  }

  void _mostrarLineaRecta(PuntoGeo origen, PuntoGeo destino) {
    final linea = RutaCalculada.lineaRecta(origen, destino);
    if (_ruta != linea) {
      _ruta = linea;
      notifyListeners();
    }
  }

  /// C-L03-5: ni cálculos nuevos ni resultados tardíos después de terminar.
  void _detenerRuta() {
    _rutasDetenidas = true;
    _solicitudRuta++;
    _temporizadorRuta?.cancel();
    _temporizadorRuta = null;
    _hayPendienteRuta = false;
    _calculandoRuta = false;
  }

  @override
  void dispose() {
    _detenerRuta();
    _sub?.cancel();
    _subPosicion?.cancel();
    super.dispose();
  }
}
