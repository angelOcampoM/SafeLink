// CAPA: DOMINIO — errores que el negocio sabe nombrar
// Reflejan los `error.code` de la API (sección 7): { "error": { "code", "message" } }.
// El ViewModel los atrapa y muestra `mensaje`.
// No hace: no sabe de HTTP; el `nube_` traduce el JSON de error a estas clases.

class ErrorDominio implements Exception {
  const ErrorDominio(this.codigo, this.mensaje);
  final String codigo;

  /// Mensaje en español listo para mostrar.
  final String mensaje;

  @override
  String toString() => '$codigo: $mensaje';
}

class CredencialesInvalidasError extends ErrorDominio {
  const CredencialesInvalidasError() : super('INVALID_CREDENTIALS', 'Correo o contraseña incorrectos');
}

class CorreoRegistradoError extends ErrorDominio {
  const CorreoRegistradoError() : super('EMAIL_TAKEN', 'Ese correo ya está registrado');
}

class UsuarioBloqueadoError extends ErrorDominio {
  const UsuarioBloqueadoError() : super('USER_BLOCKED', 'Tu cuenta está bloqueada temporalmente');
}

class AlertaTomadaError extends ErrorDominio {
  const AlertaTomadaError() : super('ALERT_TAKEN', 'Otro guardia ya aceptó esta alerta');
}

class FueraDeGeocercaError extends ErrorDominio {
  const FueraDeGeocercaError(this.metrosRestantes) : super('OUTSIDE_GEOFENCE', 'Aún no estás en el punto de la alerta');
  final double metrosRestantes;
}

class EstadoInvalidoError extends ErrorDominio {
  const EstadoInvalidoError(String mensaje) : super('INVALID_STATE', mensaje);
}

class NoEncontradoError extends ErrorDominio {
  const NoEncontradoError([String mensaje = 'No encontramos lo que buscabas']) : super('NOT_FOUND', mensaje);
}

class SinSesionError extends ErrorDominio {
  const SinSesionError() : super('UNAUTHORIZED', 'Tu sesión terminó. Vuelve a iniciar sesión.');
}

/// La red o el servidor fallaron (latencia, caída, `tasaFallo` del servicio falso).
class ServicioNoDisponibleError extends ErrorDominio {
  const ServicioNoDisponibleError() : super('SERVICE_UNAVAILABLE', 'No pudimos conectar con el servidor. Intenta de nuevo.');
}

/// 429: la API pide esperar antes de reintentar (C-L01-3b, auditoría B).
///
/// [reintentarEn] sale de la cabecera `Retry-After` y queda **siempre** entre 1 s y 300 s
/// (corrección F). Si la cabecera faltaba, el valor es el de por defecto: 60 s.
class DemasiadasPeticionesError extends ErrorDominio {
  DemasiadasPeticionesError([Duration reintentarEn = const Duration(seconds: 60)])
      : reintentarEn = _acotado(reintentarEn),
        super('TOO_MANY_REQUESTS', 'Demasiados intentos. Espera un momento e intenta de nuevo.');

  /// Espera antes del único reintento permitido.
  final Duration reintentarEn;

  static Duration _acotado(Duration espera) {
    if (espera < const Duration(seconds: 1)) return const Duration(seconds: 1);
    if (espera > const Duration(seconds: 300)) return const Duration(seconds: 300);
    return espera;
  }
}
