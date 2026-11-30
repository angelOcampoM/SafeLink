// CAPA: PRESENTACIÓN — ViewModel
// G-02 Recepción (banner "Alerta entrante") · G-03 Listado por cercanía y prioridad, con filtros · Fuera de turno
// Carga el perfil, escucha las alertas disponibles (Observer sobre el Stream),
// detecta las que llegan nuevas para avisar y aplica los filtros elegidos.
// El orden por prioridad ya viene del dominio; el banner ignora los filtros.
// G-02 (DEC-08, DEC-09, DEC-10 y DEC-11): estado de avisos, ajustes, sin duplicados y retiro.
// No importa material.dart y no navega.

import 'dart:async';

import '../../datos/alerta_guardia_repository.dart';
import '../../datos/avisos_push.dart';
import '../../datos/notificaciones_alerta.dart';
import '../../dominio/dominio.dart';
import '../comun/estado_vista.dart';
import '../comun/view_model.dart';
import '../sesion/sesion_view_model.dart';
import 'coordinador_avisos.dart';

class ListadoAlertasViewModel extends ViewModel {
  ListadoAlertasViewModel(
    this._alertas,
    this._sesion, {
    NotificacionesAlerta? notificaciones,
    RegistroAvisosAbiertos? abiertos,
    AvisosPush? push,
    DateTime Function()? reloj,
  })  : _notificaciones = notificaciones ?? const NotificacionesAlertaApagadas(),
        _abiertos = abiertos ?? RegistroAvisosAbiertos(),
        _push = push ?? const AvisosPushApagados(),
        _reloj = reloj ?? DateTime.now;

  final AlertaGuardiaRepository _alertas;
  final SesionViewModel _sesion;
  final NotificacionesAlerta _notificaciones;
  final RegistroAvisosAbiertos _abiertos;
  final AvisosPush _push;
  final DateTime Function() _reloj;

  EstadoVista<Guardia> perfil = const Cargando();

  /// Todas las disponibles, SIN filtrar (Vacío = no hay ninguna en la zona).
  EstadoVista<List<AlertaPriorizada>> estado = const Cargando();

  FiltroAlertasDisponibles filtro = const FiltroAlertasDisponibles();

  /// La alerta nueva de mayor prioridad que llegó desde la última vez (G-02).
  AlertaPriorizada? entrante;

  /// G-02 (C-L02-6): estado de permisos de aviso. `null` mientras no se ha revisado.
  EstadoAvisos? avisos;

  bool get mostrarAvisoPermisos => avisos?.faltaAlgo ?? false;
  bool get faltaNotificaciones => avisos?.faltaNotificaciones ?? false;
  bool get faltaPantallaCompleta => avisos?.faltaPantallaCompleta ?? false;
  bool get mostrarAvisoBateria => avisos?.faltaBateria ?? false;

  StreamSubscription<List<AlertaPriorizada>>? _sub;
  Set<String>? _vistas;

  DateTime get ahora => _reloj();
  Guardia? get guardia => perfil.datos;

  // ── Filtros (G-03) ──
  /// Lo que se ve en la lista: las disponibles con el filtro y el orden aplicados.
  List<AlertaPriorizada> get filtradas => filtro.aplicar(estado.datos ?? const []);
  int get total => estado.datos?.length ?? 0;
  bool get hayFiltros => filtro.hayFiltros;

  void cambiarMetodo(MetodoDisparo? metodo) => _filtrar(
        FiltroAlertasDisponibles(metodo: metodo, distanciaMaxMetros: filtro.distanciaMaxMetros, evidencia: filtro.evidencia, orden: filtro.orden),
      );

  void cambiarDistancia(int? metros) => _filtrar(
        FiltroAlertasDisponibles(metodo: filtro.metodo, distanciaMaxMetros: metros, evidencia: filtro.evidencia, orden: filtro.orden),
      );

  void cambiarEvidencia(FiltroEvidencia evidencia) => _filtrar(
        FiltroAlertasDisponibles(metodo: filtro.metodo, distanciaMaxMetros: filtro.distanciaMaxMetros, evidencia: evidencia, orden: filtro.orden),
      );

  void cambiarOrden(OrdenAlertasDisponibles orden) => _filtrar(
        FiltroAlertasDisponibles(metodo: filtro.metodo, distanciaMaxMetros: filtro.distanciaMaxMetros, evidencia: filtro.evidencia, orden: orden),
      );

  void limpiarFiltros() => _filtrar(const FiltroAlertasDisponibles());

  void _filtrar(FiltroAlertasDisponibles nuevo) {
    filtro = nuevo;
    notifyListeners();
  }

  /// Por qué no recibe alertas, o `null` si está disponible.
  String? get motivoNoDisponible {
    final g = guardia;
    if (g == null) return null;
    if (!g.perfil.tieneCobertura) return 'Aún no tienes una zona asignada. Pide al administrador tu radio de cobertura.';
    if (!g.disponibleA(ahora)) {
      return 'Tu turno es de ${g.perfil.inicioTurno} a ${g.perfil.finTurno}. No recibirás alertas hasta entonces.';
    }
    return null;
  }

  Future<void> iniciar() async {
    await revisarAvisos();
    _abiertos.removeListener(_alAbrirAviso);
    _abiertos.addListener(_alAbrirAviso);
    if (perfil is! Listo) {
      perfil = const Cargando();
      notifyListeners();
    }
    try {
      perfil = Listo(await _alertas.obtenerMiPerfil());
    } catch (e) {
      perfil = ErrorVista(ViewModel.mensajeDe(e));
      notifyListeners();
      return;
    }
    notifyListeners();
    if (motivoNoDisponible == null) _escuchar();
  }

  Future<void> recargar() => iniciar();

  /// C-L02-6: lee el estado sin preguntar. Sin push, no tiene sentido pedir nada.
  Future<void> revisarAvisos() async {
    if (!_push.disponible) {
      avisos = EstadoAvisos.noAplica;
      notifyListeners();
      return;
    }
    try {
      avisos = await _notificaciones.estado();
    } on Object {
      // Un estado que falla no puede romper el listado.
    }
    notifyListeners();
  }

  /// Las notificaciones van primero (UI-03). La pantalla completa solo cuando las
  /// notificaciones ya están y lo que falta es la pantalla completa.
  Future<void> abrirAjustesAvisos() async {
    if (faltaNotificaciones) {
      await _notificaciones.abrirAjustesNotificaciones();
    } else if (faltaPantallaCompleta) {
      await _notificaciones.abrirAjustesPantallaCompleta();
    } else {
      await _notificaciones.abrirAjustesNotificaciones();
    }
  }

  /// DEC-11: abre los ajustes de ahorro de batería (sin pedir la exención directa).
  Future<void> abrirAjustesBateria() => _notificaciones.abrirAjustesBateria();

  void _escuchar() {
    _sub?.cancel();
    _sub = _alertas.escucharAlertasDisponibles().listen(
      (lista) {
        final ids = {for (final p in lista) p.alerta.id};
        final previas = _vistas;
        if (previas != null) {
          // Corrección 2: lo que ya se abrió desde la notificación no vuelve a ser "entrante".
          final nuevas = lista.where(
            (p) => !previas.contains(p.alerta.id) && !_abiertos.fueAbierta(p.alerta.id),
          );
          if (nuevas.isNotEmpty) entrante = nuevas.first;
        }
        if (entrante != null && !ids.contains(entrante!.alerta.id)) entrante = null;
        _vistas = {...?previas, ...ids};
        if (_push.disponible) unawaited(_retirarSalvo(ids));
        estado = EstadoVista.deLista(lista);
        notifyListeners();
      },
      onError: (Object e) {
        estado = ErrorVista(ViewModel.mensajeDe(e));
        notifyListeners();
      },
    );
  }

  /// DEC-10, opción 1: las que ya no están en el stream dejan de tener notificación.
  Future<void> _retirarSalvo(Set<String> ids) async {
    try {
      await _notificaciones.retirarSalvo(ids);
    } on Object {
      // Retirar un aviso no puede romper el listado.
    }
  }

  void _alAbrirAviso() {
    final e = entrante;
    if (e == null || !_abiertos.fueAbierta(e.alerta.id)) return;
    entrante = null;
    notifyListeners();
  }

  void descartarEntrante() {
    entrante = null;
    notifyListeners();
  }

  /// "Ver" del banner: abre la alerta, retira su notificación y evita el duplicado.
  ///
  /// Devuelve `true` solo la primera vez: un segundo toque ya encuentra `entrante` vacío.
  Future<bool> abrirEntrante() async {
    final e = entrante;
    if (e == null) return false;
    final id = e.alerta.id;
    entrante = null;
    _abiertos.marcar(id);
    notifyListeners();
    try {
      await _notificaciones.retirar(id);
    } on Object {
      // Si el plugin falla, la alerta se abre igual.
    }
    return true;
  }

  Future<void> cerrarSesion() => _sesion.cerrarSesion();

  @override
  void dispose() {
    _sub?.cancel();
    _abiertos.removeListener(_alAbrirAviso);
    super.dispose();
  }
}
