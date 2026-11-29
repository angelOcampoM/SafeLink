// CAPA: PRESENTACIÓN — apertura pendiente desde una notificación (G-02 · C-L02-4)
// Guarda el `alertaId` de la notificación que abrió la app y decide a qué ruta llevarlo
// cuando ya hay sesión. La decisión es pura; la navegación la ejecuta main.dart.
// No hace: no pinta, no navega y no conoce implementaciones de datos.

import 'package:flutter/foundation.dart';

import '../../../dominio/enums.dart';
import '../../../dominio/usuario.dart';
import 'app_routes.dart';

/// Un id de alerta que espera a que haya sesión para abrir su detalle.
class AperturaPendiente extends ChangeNotifier {
  String? _alertaId;

  String? get alertaId => _alertaId;

  /// Un id nuevo reemplaza al anterior.
  void guardar(String id) {
    if (_alertaId == id) return;
    _alertaId = id;
    notifyListeners();
  }

  /// Lo entrega una sola vez y lo limpia.
  String? tomar() {
    final id = _alertaId;
    if (id == null) return null;
    _alertaId = null;
    notifyListeners();
    return id;
  }

  /// Lo descarta sin entregarlo (cierre de sesión).
  void limpiar() {
    if (_alertaId == null) return;
    _alertaId = null;
    notifyListeners();
  }
}

/// Decide si una apertura pendiente se puede navegar.
abstract final class ResolverApertura {
  /// Solo el guardia y con el teléfono desbloqueado. Sin sesión no descarta: espera al login.
  static String? destino({
    required Usuario? usuario,
    required bool bloqueado,
    required String alertaId,
  }) {
    if (usuario == null) return null;
    if (usuario.rol != RolUsuario.guardia) return null;
    if (bloqueado) return null;
    return AppRoutes.guardAlertDetail(alertaId);
  }

  /// Con otro rol la apertura se descarta; sin sesión se conserva.
  static bool debeDescartar(Usuario? usuario) =>
      usuario != null && usuario.rol != RolUsuario.guardia;
}
