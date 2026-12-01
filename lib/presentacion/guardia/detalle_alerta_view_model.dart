// CAPA: PRESENTACIÓN — ViewModel
// G-04 Detalle de alerta · G-05 Aceptación
// Carga la alerta y el perfil, calcula la distancia con el dominio y orquesta
// la aceptación: primero pregunta a ReglaAlerta, luego al repositorio.
// G-04: expone la escena del mapa (usuario, guardia, rumbo y radio) sin Flutter.
// G-02 (C-L02-7): distingue "la alerta ya no está disponible" y retira su notificación al abrir.
// No importa material.dart y no navega (devuelve el resultado).

import '../../datos/alerta_guardia_repository.dart';
import '../../datos/notificaciones_alerta.dart';
import '../../dominio/dominio.dart';
import '../comun/estado_vista.dart';
import '../comun/view_model.dart';

typedef DetalleAlerta = ({Alerta alerta, Guardia guardia});

class DetalleAlertaViewModel extends ViewModel {
  DetalleAlertaViewModel(
    this._alertas,
    this.alertaId, {
    required this.config,
    NotificacionesAlerta? notificaciones,
    DateTime Function()? reloj,
  })  : _notificaciones = notificaciones ?? const NotificacionesAlertaApagadas(),
        _reloj = reloj ?? DateTime.now;

  final AlertaGuardiaRepository _alertas;
  final String alertaId;
  final Configuracion config;
  final NotificacionesAlerta _notificaciones;
  final DateTime Function() _reloj;

  EstadoVista<DetalleAlerta> estado = const Cargando();
  bool aceptando = false;
  String? error;

  /// C-L02-7: otro guardia la tomó, se cerró o se escaló.
  bool noDisponible = false;

  /// `true` cuando otro guardia ganó la alerta: la View regresa al listado.
  bool alertaTomada = false;

  DateTime get ahora => _reloj();
  Alerta? get alerta => estado.datos?.alerta;
  bool get puedeAceptar => alerta != null && ReglaAlerta.validarAceptacion(alerta!) == null && !aceptando;

  double? get distancia {
    final d = estado.datos;
    final aqui = d?.guardia.perfil.ultimaUbicacion;
    if (d == null || aqui == null || d.alerta.ubicacion == null) return null;
    return ReglaGeocerca.distanciaMetros(aqui, d.alerta.ubicacion!);
  }

  /// G-04: la escena del mapa. `null` mientras carga o si hubo error; el detalle no lleva ruta.
  EscenaMapa? get escena {
    final d = estado.datos;
    if (d == null) return null;
    final usuario = d.alerta.ubicacion;
    final guardia = d.guardia.perfil.ultimaUbicacion;
    return EscenaMapa(
      puntos: [
        if (usuario != null)
          PuntoMapa(posicion: usuario, tipo: TipoPuntoMapa.usuario, rumbo: d.alerta.rumbo),
        if (guardia != null) PuntoMapa(posicion: guardia, tipo: TipoPuntoMapa.guardia),
      ],
      radioGeocercaMetros: config.radioGeocercaMetros,
      faltaUbicacionUsuario: usuario == null,
      faltaUbicacionGuardia: guardia == null,
    );
  }

  Future<void> cargar() async {
    noDisponible = false;
    estado = const Cargando();
    notifyListeners();
    try {
      final r = await Future.wait<Object>([_alertas.obtenerAlerta(alertaId), _alertas.obtenerMiPerfil()]);
      estado = Listo((alerta: r[0] as Alerta, guardia: r[1] as Guardia));
      try {
        await _notificaciones.retirar(alertaId);
      } on Object {
        // La notificación no puede impedir ver la alerta.
      }
    } on NoEncontradoError catch (e) {
      noDisponible = true;
      estado = ErrorVista(ViewModel.mensajeDe(e));
    } catch (e) {
      estado = ErrorVista(ViewModel.mensajeDe(e));
    }
    notifyListeners();
  }

  /// Devuelve `true` si la alerta quedó asignada a este guardia.
  Future<bool> aceptar() async {
    final a = alerta;
    if (a == null) return false;
    error = ReglaAlerta.validarAceptacion(a);
    alertaTomada = error != null;
    if (error != null) {
      notifyListeners();
      return false;
    }
    aceptando = true;
    notifyListeners();
    try {
      await _alertas.aceptarAlerta(a.id);
      return true;
    } on AlertaTomadaError catch (e) {
      error = e.mensaje;
      alertaTomada = true;
      return false;
    } catch (e) {
      error = ViewModel.mensajeDe(e);
      return false;
    } finally {
      aceptando = false;
      notifyListeners();
    }
  }
}
