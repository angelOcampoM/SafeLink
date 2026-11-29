package com.utez.safelink

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * U-05 · Puente entre Flutter y el servicio de accesibilidad que escucha el volumen.
 *
 * - `CANAL_METODOS`: iniciar/detener la escucha, abrir Ajustes y preguntar si el servicio
 *   está encendido.
 * - `CANAL_EVENTOS`: una emisión por cada pulsación. Al suscribirse se entrega la pulsación
 *   pendiente, si el servicio disparó con la app cerrada.
 *
 * G-02 · Puente de bloqueo, pantalla completa y batería en `CANAL_AVISOS`. Dart es el dueño
 * del estado sobre el bloqueo en G-02: aquí solo se ejecuta lo que pide (`mostrarSobreBloqueo`
 * y `soltarSobreBloqueo`). U-05 conserva su regla nativa con `EXTRA_ALERTA_VOLUMEN`.
 */
class MainActivity : FlutterActivity() {

    /**
     * U-05: la alerta tiene que verse aunque el teléfono esté bloqueado y la pantalla
     * apagada. R1: solo el intent de U-05 lleva el extra; un arranque normal o un intent de
     * G-02 deja las banderas en false.
     */
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val u05 = intent.getBooleanExtra(VolumenAccessibilityService.EXTRA_ALERTA_VOLUMEN, false)
        mostrarSobreBloqueo(u05)
    }

    /**
     * U-05 llega aquí porque la activity es `singleTop`. Si el intent no es de U-05, no se
     * tocan las banderas: Dart las gobierna con `mostrarSobreBloqueo` y `soltarSobreBloqueo`.
     */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(VolumenAccessibilityService.EXTRA_ALERTA_VOLUMEN, false)) {
            mostrarSobreBloqueo(true)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val mensajero = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(mensajero, CANAL_METODOS).setMethodCallHandler { llamada, respuesta ->
            when (llamada.method) {
                "iniciar" -> {
                    // Se guarda en disco, no solo en memoria: el servicio tiene que seguir
                    // escuchando aunque Android reinicie el proceso de la app.
                    VolumenAccessibilityService.guardarPreferencias(
                        this,
                        escuchar = true,
                        ventana = (llamada.argument<Number>("ventanaMs"))?.toLong(),
                    )
                    respuesta.success(null)
                }
                "detener" -> {
                    VolumenAccessibilityService.guardarPreferencias(this, escuchar = false, ventana = null)
                    respuesta.success(null)
                }
                "accesibilidadActiva" -> respuesta.success(servicioEnAjustes())
                "abrirAjustesAccesibilidad" -> {
                    startActivity(
                        Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                    respuesta.success(null)
                }
                else -> respuesta.notImplemented()
            }
        }

        EventChannel(mensajero, CANAL_EVENTOS).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(argumentos: Any?, emisor: EventChannel.EventSink?) {
                    sink = emisor
                    entregarPendiente()
                }

                override fun onCancel(argumentos: Any?) {
                    sink = null
                }
            },
        )

        MethodChannel(mensajero, CANAL_AVISOS).setMethodCallHandler { llamada, respuesta ->
            when (llamada.method) {
                "pantallaBloqueada" -> respuesta.success(keyguard().isKeyguardLocked)
                "desbloquear" -> desbloquear(respuesta)
                "mostrarSobreBloqueo" -> {
                    mostrarSobreBloqueo(true)
                    respuesta.success(null)
                }
                "soltarSobreBloqueo" -> {
                    mostrarSobreBloqueo(false)
                    respuesta.success(null)
                }
                "exentaDeAhorroBateria" -> respuesta.success(exentaDeAhorroBateria())
                "abrirAjustesBateria" -> {
                    abrirAjustesBateria()
                    respuesta.success(null)
                }
                "puedeUsarPantallaCompleta" -> respuesta.success(puedeUsarPantallaCompleta())
                "abrirAjustesPantallaCompleta" -> {
                    abrirAjustesPantallaCompleta()
                    respuesta.success(null)
                }
                else -> respuesta.notImplemented()
            }
        }
    }

    private fun keyguard(): KeyguardManager =
        getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager

    /** API 27+; en versiones menores el sistema pide desbloquear de forma normal. */
    private fun mostrarSobreBloqueo(mostrar: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(mostrar)
            setTurnScreenOn(mostrar)
        }
    }

    private fun desbloquear(respuesta: MethodChannel.Result) {
        val manager = keyguard()
        if (!manager.isKeyguardLocked) {
            respuesta.success(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            respuesta.success(false)
            return
        }
        runOnUiThread {
            manager.requestDismissKeyguard(
                this,
                object : KeyguardManager.KeyguardDismissCallback() {
                    override fun onDismissSucceeded() = respuesta.success(true)
                    override fun onDismissCancelled() = respuesta.success(false)
                    override fun onDismissError() = respuesta.success(false)
                },
            )
        }
    }

    private fun exentaDeAhorroBateria(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val energia = getSystemService(Context.POWER_SERVICE) as PowerManager
        return energia.isIgnoringBatteryOptimizations(packageName)
    }

    private fun abrirAjustesBateria() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        startActivity(
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    /**
     * `null` antes de Android 14: ahí el permiso se concede al instalar y el front debe
     * reportar `noAplica`, no un banner que no se puede resolver (D57).
     */
    private fun puedeUsarPantallaCompleta(): Boolean? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return null
        val avisos = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return avisos.canUseFullScreenIntent()
    }

    private fun abrirAjustesPantallaCompleta() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        startActivity(
            Intent(
                Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                Uri.parse("package:$packageName"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    /**
     * ¿El servicio está encendido en Ajustes? Se lee de la lista del sistema y no de
     * `estaActivo()`, porque la instancia puede no haberse creado todavía.
     */
    private fun servicioEnAjustes(): Boolean {
        val habilitados = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ) ?: return false
        val nombre = "$packageName/${VolumenAccessibilityService::class.java.name}"
        return habilitados.split(':').any { it.equals(nombre, ignoreCase = true) }
    }

    /** Pulsación que ocurrió con la app cerrada: se entrega una sola vez. */
    private fun entregarPendiente() {
        val prefs = getSharedPreferences(
            VolumenAccessibilityService.PREFS,
            Context.MODE_PRIVATE,
        )
        if (!prefs.getBoolean(VolumenAccessibilityService.CLAVE_PENDIENTE, false)) return
        val timestamp = prefs.getLong(VolumenAccessibilityService.CLAVE_TIMESTAMP, 0L)
        prefs.edit().putBoolean(VolumenAccessibilityService.CLAVE_PENDIENTE, false).apply()
        // La app estaba cerrada: la regla del dominio no vio la primera pulsación, así que se
        // entregan las dos del doble clic para que la cuente completa.
        emitirEventoVolumen(mapOf("tipo" to "pulsacion", "timestamp" to timestamp))
        emitirEventoVolumen(mapOf("tipo" to "pulsacion", "timestamp" to timestamp))
    }

    companion object {
        private const val CANAL_METODOS = "com.utez.safelink/volumen"
        private const val CANAL_EVENTOS = "com.utez.safelink/volumen_eventos"
        private const val CANAL_AVISOS = "safelink/avisos"

        @Volatile
        private var sink: EventChannel.EventSink? = null

        /** Manda el evento a Flutter. Devuelve false si nadie estaba escuchando. */
        fun emitirEventoVolumen(evento: Map<String, Any?>): Boolean {
            val destino = sink ?: return false
            return try {
                destino.success(evento)
                true
            } catch (e: IllegalStateException) {
                // El motor de Flutter ya se fue: se trata como "no entregado".
                false
            }
        }
    }
}
