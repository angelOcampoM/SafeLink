// CAPA: DOMINIO — los avisos de alerta que llegan por push (G-02 · DEC-10)
// G-02 Recepción: "una notificación por cada alerta nueva" y, con DEC-10, el aviso se retira
// cuando la alerta deja de estar disponible.
// Lee el `data` del mensaje de FCM y deriva un id de notificación estable.
// No hace: no muestra ni retira la notificación (eso es datos/notificaciones_alerta) ni conoce
// Firebase. Tampoco descarta por vencimiento: el vencimiento lo aplica FCM con el `ttl`
// (auditoría A) y `expiraEn` es solo informativo.

import 'dart:convert';

class AvisoAlerta {
  const AvisoAlerta({
    required this.alertaId,
    required this.urgente,
    this.validoPor,
    this.expiraEn,
  });

  final String alertaId;
  final bool urgente;

  /// Segundos que le quedaban al aviso cuando el servidor lo envió (LOGIC-05, corrección E).
  /// Es una duración, no una hora: LOGIC-02 la usa para `timeoutAfter` sin mirar el reloj.
  final Duration? validoPor;

  /// `expiresAt` del backend en UTC. **Solo informativo**: ninguna regla lo usa.
  final DateTime? expiraEn;

  /// El `alertId` de la API es un UUID canónico.
  static final RegExp idValido = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// `null` si el mensaje no es una alerta o viene mal formado: se ignora sin ruido.
  static AvisoAlerta? desdeDatos(Map<String, Object?> datos) {
    if (datos['type'] != 'alert') return null;
    final id = datos['alertId'];
    if (id is! String || !idValido.hasMatch(id)) return null;
    final urgente = datos['urgent'];
    if (urgente != 'true' && urgente != 'false') return null;
    return AvisoAlerta(
      alertaId: id,
      urgente: urgente == 'true',
      validoPor: _validoPor(datos['validForSeconds']),
      expiraEn: _expiraEn(datos['expiresAt']),
    );
  }

  /// `validForSeconds` es texto con un entero ≥ 1. Si falta, viene vacío, es `0`, negativo o no
  /// es un entero, `validoPor == null` y el aviso **se acepta igual** (C-L01-2, corrección E).
  static Duration? _validoPor(Object? valor) {
    if (valor is! String) return null;
    final segundos = int.tryParse(valor.trim());
    if (segundos == null || segundos < 1) return null;
    return Duration(seconds: segundos);
  }

  /// `expiresAt` es ISO-8601 UTC. Si falta o está mal formado, `null` y el aviso se acepta
  /// igual: no se pierde una alerta por un campo auxiliar (C-L01-2, corrección E).
  static DateTime? _expiraEn(Object? valor) {
    if (valor is! String) return null;
    return DateTime.tryParse(valor)?.toUtc();
  }

  int get idNotificacion => idNotificacionDe(alertaId);
}

/// Id de la notificación derivado de [alertaId] (DEC-08).
///
/// FNV-1a de 32 bits sobre los bytes UTF-8, enmascarado a 31 bits. Es estable entre
/// ejecuciones e isolates, a diferencia de `String.hashCode`. Con eso un aviso repetido
/// reemplaza al anterior en vez de duplicarse.
int idNotificacionDe(String alertaId) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(alertaId)) {
    hash = (hash ^ byte) & 0xffffffff;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

/// Aviso de cierre de una alerta (DEC-10, opción 2): el backend lo envía cuando la alerta sale
/// de `searching`. Solo lleva el id; ni nombre, teléfono ni ubicación.
class CierreAviso {
  const CierreAviso({required this.alertaId});

  final String alertaId;

  /// `null` si el mensaje no es un cierre o viene mal formado.
  static CierreAviso? desdeDatos(Map<String, Object?> datos) {
    if (datos['type'] != 'alert_closed') return null;
    final id = datos['alertId'];
    if (id is! String || !AvisoAlerta.idValido.hasMatch(id)) return null;
    return CierreAviso(alertaId: id);
  }

  int get idNotificacion => idNotificacionDe(alertaId);
}
