# SafeLink — Plan de pruebas

Cada caso del esquema de pruebas del equipo, con la prueba automatizada que lo
cubre. **136 casos: 29 de Usuario, 80 de Guardia y 27 de Administrador.**

Estado al 29/11/2026 · rama `fix/calidad-ui-G02-G04-G06` · **956 pruebas pasan**,
`flutter analyze` sin incidencias.

| | Significado |
|---|---|
| ✅ | Cubierto por una prueba automatizada que corre en `flutter test` |
| 📱 | Solo verificable en dispositivo físico: **no automatizable hoy** |

---

## Usuario protegido — 29 casos · 29 cubiertos

| Historia | Qué comprueba | Tipo | | Prueba |
|---|---|---|---|---|
| U-01 | Errores de validación junto a cada campo | Interfaz | ✅ | `u01_registro_test` |
| U-01 | Validadores de correo, teléfono y contraseña | Unitaria | ✅ | `regla_registro_test` |
| U-01 | Rol correcto y correos no duplicados | Integración | ✅ | `u01_registro_test` |
| U-02 | Mensaje de error y solicitud de permisos | Interfaz | ✅ | `u02_login_test`, `u01_permisos_test` |
| U-02 | Redirección según el rol | Unitaria | ✅ | `redireccion_rol_test` |
| U-02 | Inicio de sesión y persistencia | Integración | ✅ | `u02_sesion_persistente_test`, `sesion_view_model_test` |
| U-03 | Cuenta regresiva y botón Cancelar | Interfaz | ✅ | `u03_u08_usuario_test` |
| U-03 | Lógica del temporizador | Unitaria | ✅ | `inicio_view_model_test` |
| U-03 | Envío al terminar la cuenta | Integración | ✅ | `inicio_view_model_test` |
| U-04 | Aparición y resaltado de la zona de descarte | Interfaz | ✅ | `u03_u08_usuario_test` |
| U-04 | Soltar dentro o fuera de la zona | Unitaria | ✅ | `inicio_view_model_test` |
| U-04 | Sin límite de tiempo al mantener | Interfaz | ✅ | `u03_u08_usuario_test` |
| U-04 | Registro según la acción final | Integración | ✅ | `inicio_view_model_test` |
| U-05 | Detección del doble clic | Unitaria | ✅ | `regla_doble_clic_test` |
| U-05 | Registro de la alerta y vibración | Integración | ✅ | `disparo_rapido_test` |
| U-05 | Configuración y notificación persistente | Interfaz | ✅ | `disparo_rapido_test` |
| U-06 | Captura completa al disparar | Integración | ✅ | `inicio_view_model_test` |
| U-06 | Origen de los datos de la evidencia | Unitaria | ✅ | `inicio_view_model_test` |
| U-06 | Comportamiento cuando la foto no se genera | Integración | ✅ | `inicio_view_model_test` |
| U-06 | Aviso cuando no hay coordenadas válidas | Interfaz | ✅ | `u03_u08_usuario_test` |
| U-07 | Indicador de ubicación compartida | Interfaz | ✅ | `u03_u08_usuario_test` |
| U-07 | Inicio y fin de la transmisión | Unitaria | ✅ | `seguimiento_ubicacion_test` |
| U-07 | Transmisión mientras la alerta está activa | Integración | ✅ | `seguimiento_ubicacion_test` |
| U-08 | Estados de la pantalla de espera | Interfaz | ✅ | `u03_u08_usuario_test` |
| U-08 | Cálculo del tiempo estimado | Unitaria | ✅ | `regla_eta_test` |
| U-08 | Actualización en vivo y privacidad del guardia | Integración | ✅ | `u03_u08_usuario_test` |
| U-09 | Habilitación del botón "Ya fui atendido" | Interfaz | ✅ | `u03_u08_usuario_test` |
| U-09 | Reglas de cierre de la alerta | Unitaria | ✅ | `regla_alerta_test` |
| U-09 | Escalamiento por falta de confirmación | Integración | ✅ | `regla_alerta_test`, `simulaciones_test` |

---

## Guardia de respuesta — 80 casos · 68 cubiertos · 12 📱

| Historia | Qué comprueba | Tipo | | Prueba |
|---|---|---|---|---|
| G-01 | Pantalla de inicio de sesión y rechazo de accesos | Interfaz | ✅ | `u02_login_test` |
| G-01 | Redirección según el rol | Unitaria | ✅ | `redireccion_rol_test` |
| G-01 | Acceso solo con cuentas creadas por el administrador | Integración | ✅ | `editar_guardia_view_model_test`, `contrato_repositorios_test` |
| G-02 | Filtro de guardias que reciben la notificación | Unitaria | ✅ | `alertas_por_guardia_test` |
| G-02 | Apertura del detalle desde la notificación | Interfaz y unitaria | ✅ | `coordinador_avisos_test` · 📱 P-16 |
| G-02 | Envío solo a los guardias que corresponden | Integración | ✅ | `alertas_por_guardia_test` |
| G-02 | Recepción en Android con el teléfono en silencio | Integración | 📱 | Requiere dispositivo |
| G-02 | Recepción en iOS | Integración | 📱 | Requiere dispositivo |
| G-02 | Lectura del payload del push y `idNotificacion` estable | Unitaria | ✅ | `aviso_alerta_test` |
| G-02 | Registro del token tras el login, al renovarse y borrado local al cerrar sesión | Unitaria | ✅ | `registro_dispositivo_test` |
| G-02 | El reintento por 429 se cancela si la sesión cambió de usuario o se cerró | Unitaria | ✅ | `registro_dispositivo_test` |
| G-02 | El 429 lleva el `Retry-After` de la cabecera, o 60 s si falta, entre 1 s y 300 s | Unitaria | ✅ | `retry_after_test`, `errores_test` |
| G-02 | Lectura de `validForSeconds`, `expiresAt` y del mensaje `alert_closed` | Unitaria | ✅ | `aviso_alerta_test`, `despacho_aviso_test` |
| G-02 | Arranque sin configuración de Firebase | Unitaria | ✅ | `avisos_push_fcm_test` |
| G-02 | Notificación sin datos personales e id derivado de la alerta | Unitaria | ✅ | `detalles_notificacion_test` |
| G-02 | Sin banner duplicado al abrir desde la notificación, en ambos sentidos | Interfaz y unitaria | ✅ | `listado_alertas_view_model_test`, `g02_avisos_guardia_test` |
| G-02 | Apertura en frío: login → detalle → atrás → listado | Interfaz | ✅ | `g02_apertura_desde_notificacion_test` |
| G-02 | Alarma con el teléfono bloqueado: vista neutra y desbloqueo antes del detalle | Unitaria | ✅ | `coordinador_avisos_test`, `alarma_bloqueo_test` · 📱 P-16 |
| G-02 | Pantalla completa sin toque | Unitaria | ✅ | `detalles_notificacion_test`, `coordinador_avisos_test` · 📱 P-19 |
| G-02 | Sonido propio, pantalla completa y toque en APK release (R8) | Interfaz | 📱 | P-15 |
| G-02 | App cerrada a la fuerza | Integración | 📱 | Limitación de plataforma |
| G-02 | Fabricante con ahorro de batería agresivo (Xiaomi/Huawei) | Integración | 📱 | P-09, con el banner de DEC-11 |
| G-02 | Aviso en primer plano fuera del listado: notificación sin pantalla completa | Unitaria | ✅ | `coordinador_avisos_test` · 📱 P-18 |
| G-02 | Retiro del aviso al salir del stream o con `alert_closed`, y `timeoutAfter` acotado | Unitaria | ✅ | `listado_alertas_view_model_test`, `detalles_notificacion_test` · 📱 P-17 |
| G-02 | Con el reloj del teléfono adelantado, la alerta se muestra igual | Unitaria | ✅ | `detalles_notificacion_test` · 📱 P-21 |
| G-02 | El arranque no espera más de 3 s a los avisos | Unitaria | ✅ | `coordinador_avisos_test` |
| G-02 | Ningún frame de otra pantalla sobre el bloqueo | Interfaz | 📱 | P-16 |
| G-02 | `flutter build apk --release` con AGP 9.1.1 | Integración | 📱 | P-15 |
| G-02 | Cerrar sesión retira solo los avisos del canal de G-02, no otras notificaciones | Unitaria | ✅ | `notificaciones_alerta_locales_test` |
| G-02 | Dos activaciones antes del frame conservan la ventana sobre el bloqueo | Unitaria | ✅ | `alarma_bloqueo_test` |
| G-02 | El aviso de primer plano usa el tope de `minutosAceptacion` de la app | Unitaria | ✅ | `notificaciones_alerta_locales_test` |
| G-02 | Antes de Android 14 el estado de pantalla completa es `noAplica` | Unitaria | ✅ | `pantalla_bloqueo_test` |
| G-02 | Con notificaciones y pantalla completa denegadas, primero se abren las notificaciones | Unitaria | ✅ | `listado_alertas_view_model_test` |
| G-02 | Con solo la pantalla completa denegada, se abre su ajuste | Unitaria | ✅ | `listado_alertas_view_model_test` |
| G-02 | `faltaNotificaciones` distingue las notificaciones de la pantalla completa | Unitaria | ✅ | `listado_alertas_view_model_test` |
| G-02 | Banner de permisos del guardia y botón Abrir ajustes | Interfaz | ✅ | `g02_avisos_guardia_test` |
| G-02 | Banner con ambos permisos denegados muestra el texto de notificaciones | Interfaz | ✅ | `g02_avisos_guardia_test` |
| G-02 | Alerta abierta desde la notificación que ya no está disponible | Interfaz | ✅ | `g02_avisos_guardia_test` |
| G-02 | Pantalla completa negada en Android 14+ y concedida desde Ajustes | Interfaz | 📱 | P-04 |
| G-02 | Banner de ahorro de batería y botón Abrir ajustes | Interfaz | ✅ | `g02_avisos_guardia_test` · 📱 P-09 |
| G-02 | Vista de alarma sobre el bloqueo sin datos personales | Interfaz | ✅ | `g02_alarma_bloqueo_test` · 📱 P-16 y P-19 |
| G-03 | Función de ordenamiento de alertas | Unitaria | ✅ | `regla_prioridad_test` |
| G-03 | Información e indicadores de cada tarjeta | Interfaz | ✅ | `g03_filtros_listado_test`, `ds_componentes_test` |
| G-03 | Estado vacío del listado | Interfaz | ✅ | `g03_recarga_guardia_test` |
| G-03 | Filtro del listado por radio y turno | Integración | ✅ | `alertas_por_guardia_test` |
| G-03 | Actualización del listado en tiempo real | Integración | ✅ | `listado_alertas_view_model_test` |
| G-04 | Elementos de la pantalla de detalle | Interfaz | ✅ | `guardia_detalle_navegacion_test` |
| G-04 | Conversión del rumbo a la orientación en el mapa | Unitaria | ✅ | `regla_geocerca_test` |
| G-04 | Carga de los datos de la alerta seleccionada | Integración | ✅ | `detalle_alerta_view_model_test` |
| G-04 | Indicación de evidencia incompleta | Interfaz | ✅ | `guardia_detalle_navegacion_test` |
| G-04 | La foto se amplía a pantalla completa y se cierra | Interfaz | ✅ | `g04_foto_evidencia_test` |
| G-04 | Visor de foto: doble toque centrado, reinicio de zoom al cerrar y área táctil de Cerrar | Interfaz | ✅ | `g04_foto_evidencia_test` |
| G-04 | Ubicación no disponible cuando la alerta no trae ubicación | Interfaz | ✅ | `g04_foto_evidencia_test` |
| G-04 | Escena del mapa con el punto del usuario, el rumbo y la falta de ubicación | Unitaria | ✅ | `escena_mapa_test`, `detalle_alerta_view_model_test` |
| G-04 | El detalle muestra el mapa con el cono cuando hay rumbo y sin cono cuando no lo hay | Interfaz | ✅ | `mapa_safelink_test` |
| G-05 | Botón de aceptar y cambio de estado | Interfaz | ✅ | `guardia_detalle_navegacion_test` |
| G-05 | Reglas de aceptación | Unitaria | ✅ | `regla_alerta_test` |
| G-05 | Aceptación simultánea desde dos dispositivos | Integración | ✅ | `detalle_alerta_view_model_test` |
| G-06 | Elementos de la pantalla de navegación | Interfaz | ✅ | `guardia_detalle_navegacion_test` |
| G-06 | Cálculo de la distancia restante | Unitaria | ✅ | `regla_geocerca_test` |
| G-06 | Actualización de la ruta cuando el usuario se mueve | Integración | ✅ | `navegacion_view_model_test` |
| G-06 | La escena se actualiza con la posición del usuario y del guardia | Unitaria | ✅ | `navegacion_view_model_test` |
| G-06 | La actualización se detiene cuando la alerta se cierra | Unitaria | ✅ | `navegacion_view_model_test` |
| G-06 | Mapa real en el teléfono | Integración | 📱 | Requiere teléfono y teselas |
| G-06 | Apertura de la ruta en Google Maps | Integración | 📱 | Requiere `url_launcher` y app externa |
| G-06 | Ruta en línea recta entre el guardia y el usuario | Unitaria | ✅ | `ruta_calculada_test`, `navegacion_view_model_test` |
| G-06 | Ruta por calles con OSRM y vuelta a la línea recta si falla | Unitaria | ✅ | `proveedor_ruta_osrm_test` |
| G-06 | La ruta se recalcula al moverse el usuario, con un cálculo a la vez | Unitaria | ✅ | `navegacion_view_model_test` |
| G-06 | Ruta por calles en el teléfono | Integración | 📱 | Solo con `RUTA_OSRM_URL` |
| G-06 | La navegación muestra la ruta y el texto "Línea recta" | Interfaz | ✅ | `mapa_safelink_test` |
| G-06 | La cámara sigue los puntos y "Centrar" aparece al mover el mapa | Interfaz | ✅ | `mapa_safelink_test` (y 📱 P-20) |
| G-06 | Vista de final para Sin respuesta y Resuelta por administrador | Interfaz | ✅ | `g06_navegacion_final_test` |
| G-06 | Calculando ubicación… sin tiempo estimado mientras no hay distancia | Interfaz | ✅ | `g06_navegacion_final_test` |
| G-06 | Atribución visible en el mapa real | Interfaz | 📱 | Requiere teléfono y teselas |
| G-07 | Validación de la geocerca | Unitaria | ✅ | `regla_geocerca_test` |
| G-07 | Estado del botón "Llegué" | Interfaz | ✅ | `guardia_detalle_navegacion_test` |
| G-07 | Registro de la llegada | Integración | ✅ | `guardia_detalle_navegacion_test`, `navegacion_view_model_test` |
| G-02 | Vista de bloqueo sin desbordes y con objetivos táctiles de 48 dp con etiqueta en 6 tamaños y 3 escalas de texto. Su piso de contraste de 3:1 se mide solo en `contraste_piso_3_1_test`, a 360x800 con escala 1.0 | Interfaz | ✅ | `calidad_g02_g04_g06_test` (18 de 18), `contraste_piso_3_1_test` |
| G-04 / G-06 | Tarjeta de distancia, estado de espera, pantalla de ruta y botón "Llegué" sin desbordes y con objetivos táctiles de 48 dp con etiqueta en 6 tamaños y 3 escalas. La matriz mide además el piso de 3:1 del texto dentro de tarjetas; el del botón "Llegué" se mide solo en `contraste_piso_3_1_test`, a 360x800 con escala 1.0 | Interfaz | ✅ | `calidad_g02_g04_g06_test` (90 de 90), `contraste_piso_3_1_test` |
| G-02 / G-04 / G-06 | Vistas de final, detalle, ruta y banners del listado en 6 tamaños y 3 escalas | Interfaz | ✅ | `calidad_g02_g04_g06_test` (144 de 144) |

---

## Administrador — 27 casos · 27 cubiertos

| Historia | Qué comprueba | Tipo | | Prueba |
|---|---|---|---|---|
| A-01 | Mensajes de validación del formulario | Interfaz | ✅ | `admin_pantallas_test` |
| A-01 | Validadores de los datos del guardia | Unitaria | ✅ | `editar_guardia_view_model_test`, `regla_registro_test` |
| A-01 | Creación de la cuenta del guardia | Integración | ✅ | `editar_guardia_view_model_test` |
| A-02 | Búsqueda y diálogo de confirmación | Interfaz | ✅ | `admin_pantallas_test` |
| A-02 | Búsqueda por nombre sin importar acentos | Unitaria | ✅ | `texto_busqueda_test`, `guardias_view_model_test` |
| A-02 | Edición de los datos del guardia | Integración | ✅ | `editar_guardia_view_model_test` |
| A-02 | Efectos de la baja de un guardia | Integración | ✅ | `guardias_view_model_test`, `historial_por_guardia_test` |
| A-03 | Selector de horario y radio en el mapa | Interfaz | ✅ | `admin_pantallas_test` |
| A-03 | Función que determina si un guardia está en turno | Unitaria | ✅ | `regla_turno_test` |
| A-03 | Efecto del turno y el radio en la recepción | Integración | ✅ | `alertas_por_guardia_test` |
| A-04 | Reglas de escalamiento | Unitaria | ✅ | `regla_alerta_test` |
| A-04 | Llegada automática de alertas a la bandeja | Integración | ✅ | `simulaciones_test` |
| A-04 | Detalle y acciones de resolución | Interfaz | ✅ | `admin_pantallas_test`, `detalle_escalada_view_model_test` |
| A-05 | Información del listado y del detalle | Interfaz | ✅ | `admin_pantallas_test` |
| A-05 | Función de filtrado | Unitaria | ✅ | `filtro_historial_test` |
| A-05 | Registro de alertas cerradas en el historial | Integración | ✅ | `historial_por_guardia_test` |
| A-06 | Cálculo de promedios y porcentajes | Unitaria | ✅ | `regla_metricas_test` |
| A-06 | Elementos del panel de métricas | Interfaz | ✅ | `admin_pantallas_test` |
| A-06 | El panel cuando no hay datos | Interfaz | ✅ | `admin_pantallas_test`, `panel_view_model_test` |
| A-06 | Filtro por rango de fechas | Integración | ✅ | `panel_view_model_test` |
| A-07 | Cálculo de métricas de un solo guardia | Unitaria | ✅ | `regla_metricas_test` |
| A-07 | Elementos de la pantalla de métricas por guardia | Interfaz | ✅ | `admin_pantallas_test` |
| A-07 | Actualización con nuevas alertas y filtro de fechas | Integración | ✅ | `metricas_guardia_view_model_test` |
| A-08 | Regla de bloqueo | Unitaria | ✅ | `regla_alerta_test` |
| A-08 | Aviso al usuario bloqueado | Interfaz | ✅ | `recorrido_roles_test` |
| A-08 | Bloqueo a partir de la bandeja | Integración | ✅ | `detalle_escalada_view_model_test` |
| A-08 | Retiro manual del bloqueo | Integración | ✅ | `admin_pantallas_test`, `panel_view_model_test` |

---

## Los 12 casos que no se pueden automatizar

Son los marcados 📱 en la tabla del guardia. Necesitan servicios externos que el
proyecto todavía no tiene: notificaciones push reales (FCM), teselas de un mapa
real, un servidor OSRM, la app de Google Maps instalada y un teléfono iOS, que
además no existe (no hay carpeta `ios/`). Las partes de lógica de G-02 que sí se
automatizaron quedan marcadas ✅, pero su confirmación final sigue en P-15 a P-19 y P-21.

| Historia | Caso | Qué hace falta |
|---|---|---|
| G-02 | Recepción en Android con el teléfono en silencio | Un proyecto de Firebase |
| G-02 | Recepción en iOS | No hay app de iOS |
| G-02 | Sonido propio, pantalla completa y toque en APK release (R8) | P-15: teléfono con el APK release |
| G-02 | App cerrada a la fuerza | Limitación de plataforma: no hay entrega hasta reabrir |
| G-02 | Fabricante con ahorro de batería agresivo (Xiaomi/Huawei) | P-09: un teléfono de esos fabricantes |
| G-02 | Ningún frame de otra pantalla sobre el bloqueo | P-16: teléfono bloqueado |
| G-02 | `flutter build apk --release` con AGP 9.1.1 | P-15: compilación y firma con las llaves del equipo |
| G-02 | Pantalla completa negada en Android 14+ y concedida desde Ajustes | P-04: teléfono con Android 14+ |
| G-06 | Mapa real en el teléfono | Un teléfono con red y teselas (OSM o un servidor propio) |
| G-06 | Apertura de la ruta en Google Maps | La app de Google Maps instalada (no hace falta clave: se abre con `url_launcher`) |
| G-06 | Ruta por calles en el teléfono | Un servidor OSRM con `RUTA_OSRM_URL` |
| G-06 | Atribución visible en el mapa real | Un teléfono con red y teselas (OSM o un servidor propio) |

**Acuerdo del equipo:** quedan marcados como *prueba manual en dispositivo*. Se
ejecutan una vez cuando existan esas credenciales y se adjunta la captura como
evidencia. Si se dejaran como pruebas automatizadas estarían en rojo para siempre
sin que eso signifique nada.

**Lo que sí se verificó en un teléfono** (vivo V2441, Android 16, el 22/11/2026):
los permisos del sistema, la cámara, el GPS, el rumbo y el doble clic de volumen
con la pantalla apagada y bloqueada. Ese paso encontró cuatro fallos que ninguna
prueba automática podía ver, porque viven en la frontera con el sistema operativo
(ver D53 en `DECISIONES.md`). Detalle y pasos en `CONEXION_DISPOSITIVO.md` §11-§12.

## Backend, tarjeta BE-04 (despacho de alertas al guardia)

Casos del backend que cubren, del lado del servidor, las historias G-02, G-03, G-05 (HU-11, HU-12 y HU-24 del issue #54, D33) y las de soporte G-04, G-06 y G-07. Se ejecutan con `npm test` desde `backend/` (Vitest). Las pruebas de integración usan Postgres real (`safelink_test`; ver `backend/README.md`); las unitarias no necesitan base. Rutas de archivo relativas a `backend/tests/`. Este bloque no cuenta en los 136 casos del front. Ninguna de estas pruebas toca FCM real (D43).

| Historia | Qué comprueba | Tipo | Prueba |
|---|---|---|---|
| G-02 / HU-11 | El push se envía al crear la alerta con ubicación o al llegar la primera ubicación; no por movimiento; no si ya no está en `searching` o no hay guardias con token | Integración | `integration/despacho/push-alerta.test.ts` |
| G-02 | Destinatarios: solo guardias en radio, en turno, activos, sin ignorar y con sesión viva (revocada o vencida no reciben); un solo envío con tokens sin repetidos | Integración | `integration/despacho/push-alerta.test.ts` |
| G-02 | Tope `PUSH_MAX_TOKENS_PER_ALERT` (los más cercanos) y su validación de rango | Integración y unitaria | `integration/despacho/push-alerta.test.ts`, `unit/be04-despacho-env.test.ts` |
| G-02 | El push no retrasa ni rompe la respuesta HTTP; los fallos se absorben; los logs solo llevan ids y conteos | Integración | `integration/despacho/push-alerta.test.ts` |
| G-02 | Formato FCM v1 (datos en texto, bloque `android` y `apns`), OAuth con JWT RS256, reintentos, `Retry-After`, redirecciones | Unitaria (con `fetch` simulado) | `unit/be04-push.test.ts` |
| G-02 | Tokens inválidos: solo `404 UNREGISTERED` o `400` con `message.token`; salvaguarda cuando todos salen inválidos; no se borran tokens ajenos | Unitaria e integración | `unit/be04-push.test.ts`, `integration/despacho/push-alerta.test.ts` |
| G-02 | Cuenta de servicio inválida (la API no arranca, el error no muestra su contenido); `none` por defecto; no-op y doble de pruebas | Unitaria | `unit/be04-push.test.ts`, `unit/be04-server-arranque.test.ts` |
| G-02 | Token de dispositivo: registro idempotente y reasignación, validación (400), solo `guard` (401/403), rate limit (429), logout y revocación borran los tokens, token no aparece en respuestas ni logs | Integración | `integration/dispositivos/device-token.test.ts`, `device-token-limite.test.ts`, `device-token-logs.test.ts` |
| G-02 | Apertura del detalle desde la notificación; recepción en Android en silencio y en iOS | 📱 | Requiere FCM y dispositivo (D45): **no automatizable hoy** |
| G-02 | El aviso lleva `validForSeconds` igual al `ttl` restante, y `expiresAt` | Unitaria | `unit/be04-push.test.ts` |
| G-02 | Aceptar o escalar una alerta en `searching` envía `alert_closed` a los destinatarios | Integración | `integration/despacho/push-alerta.test.ts` |
| G-02 | El cierre no lleva `apns` ni datos personales | Unitaria | `unit/be04-push.test.ts` |
| G-02 | El aviso desaparece en el teléfono | 📱 P-17 | Requiere dispositivo |
| G-03 / HU-12 | Canal `guard/alerts`: permisos antes de abrir el stream, snapshot por guardia, visibilidad, `userPhone` nulo, orden y cifras, cambios en vivo, límite de conexiones por (usuario, canal) | Integración | `integration/guardia/canal-guard-alerts.test.ts`, `unit/be04-sse-multicanal.test.ts` |
| G-03 | Orden del listado (urgentes primero, luego `score`), equivalente a `regla_prioridad.dart` | Unitaria | `unit/be04-prioridad.test.ts` |
| G-03 | `ignore`: idempotente, desaparece solo para ese guardia, 404 idéntico para lo no visible, alerta propia asignada sin efecto, permisos, tiempo real | Integración | `integration/guardia/guardia-ignorar.test.ts` |
| G-04 | `GET /guard/alerts/:id`: alertas visibles y 404 con el mismo cuerpo para lo demás; canal `guard/alerts/:id` (asignada, disponible, ajena, `:id` no UUID, seguridad de datos) | Integración | `integration/guardia/guardia-lectura.test.ts`, `integration/guardia/canal-guard-alerta-detalle.test.ts` |
| G-01 / extra | `GET /guard/me`, `/guard/history` y `/guard/metrics`; sin `passwordHash`; minimización de datos (D23) y cálculo de métricas | Integración y unitaria | `integration/guardia/guardia-lectura.test.ts`, `unit/be04-metricas-y-vista-guardia.test.ts` |
| G-05 / HU-24 | `accept`: éxito, 404 idéntico, `ALERT_TAKEN`, "ya atiendes otra" (D36), permisos, el guardia no cierra la alerta, aceptación simultánea (concurrencia), tiempo real | Integración | `integration/guardia/guardia-aceptar.test.ts` |
| G-05 | Restricciones de base: `alerts_guard_absent_chk` y `alerts_one_active_per_guard_idx` | Integración (BD) | `integration/db/restricciones-asignacion.test.ts` |
| G-06 | `PUT /guard/location`: éxito, validación, permisos, el dueño recibe el ETA nuevo, rate limit por guardia, logs sin coordenadas | Integración | `integration/guardia/guardia-ubicacion.test.ts`, `integration/guardia/guardia-ubicacion-limite.test.ts` |
| G-07 | `arrive`: éxito, 404, 409 si ya no está en `in_progress`, 422 `OUTSIDE_GEOFENCE` con `remainingMeters` (y `null` sin ubicación), permisos, concurrencia, tiempo real | Integración | `integration/guardia/guardia-llegada.test.ts` |
| U-08 / D47 | ETA del dueño redondeado y ajustado a la celda; guardia y admin ven el exacto; ubicaciones falsas solo revelan la celda | Unitaria e integración | `unit/be04-llegada-eta.test.ts`, `integration/guardia/guardia-llegada.test.ts` |
| G-02 a G-07, U-03, U-09 | Flujo completo de una alerta con las rutas reales del guardia | Integración | `integration/flujo/flujo-completo.test.ts` |
| Permisos | Matriz rol × ruta (incluye las rutas y canales de BE-04 y el token de dispositivo) y paridad de la política con el contrato | Integración y unitaria | `integration/seguridad/matriz-permisos.test.ts`, `unit/politicas-contrato.test.ts` |

## Piso de contraste 3:1 en texto e íconos

Decisión del dueño del 29/11/2026. El criterio es un **piso de 3:1** para todo texto e ícono, medido con los colores reales (primer plano contra el fondo real, con opacidad). Por debajo de 3:1 es un defecto. De 3:1 en adelante se acepta; los elementos entre 3:1 y 4.5:1 se listan abajo.

**Exención única.** Los botones deshabilitados o cargando (texto e ícono) quedan fuera del piso: motivo "componente inactivo, exento de contraste". Su texto es `#64748B` sobre `#273449` (2.64:1) y no se cambia (`disabledForegroundColor` queda como está). La prueba lo excluye de forma explícita y solo para esos estados; cualquier otro texto o ícono debe dar 3:1 o más.

**`textContrastGuideline` ya no es compuerta.** Lo reemplaza la prueba de piso. Las otras dos guías de la matriz (`androidTapTargetGuideline`, `labeledTapTargetGuideline`) siguen igual.

La prueba es `test/interfaz/contraste_piso_3_1_test.dart`. Monta los estados de la matriz de calidad (14), los botones de `SlButton` en todas sus variantes y estados, y las pantallas de usuario (8), guardia y administrador. Mide 775 textos e íconos. Los fondos con degradado se miden contra cada color del degradado y cuenta el peor caso. Un fondo que no se puede determinar, o un texto sin color, hace fallar la prueba (hoy hay 0). También monta el inicio del usuario con los permisos ya vistos, para medir el botón SOS ("ALERTA", "ENVIAR AYUDA" y su ícono, blanco sobre el extremo `#EF4444` del degradado, 3.76:1). Con `CONTRASTE_INFORME=<ruta>` escribe el resumen, la lista de 3:1 a 4.5:1 y la lista de exentos. Las fuentes de prueba de la matriz están versionadas en `test/fixtures/fonts/`; el contraste no depende de la fuente.

Cambios de color de esta rama: el fondo de `SlButton` `danger` pasa de `#F87171` a `AppColors.emergency` (`#EF4444`, blanco encima 3.76:1) y el texto de `SlButton` `success` pasa a `AppColors.background` (7.83:1, antes 2.28:1).

Elementos aceptados entre 3:1 y 4.5:1 (80 elementos en 16 pares de color). Contraste medido, color del elemento sobre el fondo:

| Contraste | Color / fondo | Elementos (pantalla) |
|---|---|---|
| 3.07 | `#64748B` / `#1E293B` | "Calculando ubicación…", "Ubicación no disponible", "Rumbo no disponible" y un ícono (detalle de alerta, tarjetas de datos y de usuario) |
| 3.15 | `#3B82F6` / `#2D3858` | "Sin guardia" y su ícono (historial del administrador) |
| 3.21 | `#EF4444` / `#482E3D` | "Buscando guardia", su ícono y las iniciales "MÁ" y "GQ" (alertas del guardia, historial del administrador) |
| 3.22 | `#64748B` / `#1C2539` | ícono de `AlertaTerminadaView` |
| 3.28 | `#3B82F6` / `#223657` | iniciales de avatar (EB, CH, RM, WO, MT, YF, MÁ, AF) y 3 íconos (inicio del usuario, guardias, escaladas, métricas, historial del guardia) |
| 3.61 | `#3B82F6` / `#2B3038` | "849 m" (alertas del guardia) |
| 3.68 | `#FFFFFF` / `#3B82F6` | texto e ícono de los botones `primary` (login, registro, guardar, aceptar alerta, ver detalle, volver, continuar, nuevo guardia) |
| 3.75 | `#64748B` / `#0F172A` | "Mapa simulado", "Buscar por nombre", "Mínimo 8 caracteres y un número", ayuda del texto de resolución |
| 3.76 | `#FFFFFF` / `#EF4444` | botones `emergency` y `danger`, el texto e ícono de `VistaAlarmaBloqueo` y el botón SOS de inicio (texto "ALERTA", "ENVIAR AYUDA" e ícono, peor caso del degradado) |
| 3.78 | `#3B82F6` / `#312B25` | "Abrir ajustes" (aviso del listado) |
| 3.79 | `#3B82F6` / `#2B2B3C` | "350 m" (alertas del guardia) |
| 3.98 | `#3B82F6` / `#1E293B` | distancias ("849 m", "850 m", "1.5 km", "3.3 km", "11.4 km"), "Crear cuenta" y 7 íconos de tarjetas (el "849 m" es del detalle de alerta, `DetalleAlertaPage` V3) |
| 4.02 | `#3B82F6` / `#162749` | "Abrir ajustes", "Ahorro de batería activo" y 3 íconos (avisos y espera de confirmación) |
| 4.19 | `#94A3B8` / `#3A3D4E` | "Toque" y su ícono (alertas del guardia) |
| 4.39 | `#94A3B8` / `#303B4E` | "Toque" y su ícono (historial), "Fuera de turno" |
| 4.49 | `#22C55E` / `#2A463E` | "Atendida" y su ícono (historial del guardia) |

Exentos en las pantallas montadas: "Llegué, faltan 11.3 km" deshabilitado (`NavegacionPage` en camino), "Resuelta", "Incidencia del servicio" y "Falsa alarma" deshabilitados (detalle de escalada, `detalle_escalada_page.dart:128-147`) y las seis variantes de `SlButton` deshabilitadas o cargando.

## Deuda conocida de calidad

Lo que queda abierto después de G-02, G-04 y G-06. Ningún punto bloquea la entrega.

1. **`MetricTile` se desborda en el panel del administrador.** Archivo: `lib/presentacion/admin/panel_page.dart` l.199-210 (la cuadrícula) y `MetricTile` en `lib/presentacion/comun/widgets/layout_widgets.dart` l.258 en adelante, a 360x800 con escala 1.0. No se corrigió: ya estaba igual en develop `1347c69` y queda fuera de G-02, G-04 y G-06. Haría falta ajustar `childAspectRatio` o dejar que la tarjeta crezca con el texto, en una tarea aparte del panel.
2. **M10: mapas de alto fijo en horizontal.** Archivos: `lib/presentacion/guardia/widgets/navegacion_guardia.dart` l.16 (300 px) y `lib/presentacion/guardia/widgets/detalle_guardia.dart` l.15 (200 px). En horizontal 568x320 el mapa llena el viewport. No hay arreglo posible con los tokens y componentes que existen. Haría falta un alto de mapa que dependa del viewport (token nuevo o componente nuevo), decisión de diseño.
3. **`BarraTurno` copia medidas internas de `SlChip`.** Archivo: `lib/presentacion/guardia/widgets/turno_guardia.dart` l.27-31: el ancho del chip suma `2` (borde) y `14` (ícono) tomados de `SlChip`. `lib/presentacion/guardia/detalle_alerta_page.dart` l.136 (`_EncabezadoUsuario`) copia las mismas medidas (el `2` y el `14`). Si `SlChip` cambia, la barra se descuadra sin que ningún error lo avise. No se corrigió porque `SlChip` no expone su ancho y tocarlo amplía el alcance. Haría falta que `SlChip` publique esas medidas o un cálculo de ancho propio, y usarlo en `BarraTurno`.
4. **`SlButton` `danger` y `emergency` ya no se distinguen.** Archivo: `lib/presentacion/comun/widgets/sl_button.dart` l.100-101: las dos variantes usan `AppColors.emergency` de fondo (decisión del 29/11/2026 para llegar al piso de 3:1 con texto blanco, 3.76:1). No se separaron porque no hay otro rojo con 3:1 sobre blanco dentro de los tokens. Haría falta un token nuevo de rojo con contraste suficiente, o dejar de usar el rojo para una de las dos variantes.
5. **Sin tokens de alto para el mapa y la foto en `AppSizes`.** Archivos: `lib/presentacion/comun/tema/app_spacing.dart` l.44 (`AppSizes`), y las constantes locales `_altoMapaRuta` (`navegacion_guardia.dart` l.16) y `_altoMedio` (`detalle_guardia.dart` l.15). No se crearon porque la tarea no admite tokens nuevos. Haría falta agregar los tokens a `AppSizes` y reemplazar las dos constantes.
6. **Contraste entre 3:1 y 4.5:1.** Se acepta como pasa. Los 80 elementos, con su contraste medido, están en la sección "Piso de contraste 3:1 en texto e íconos". Subirlos a 4.5:1 exigiría cambiar colores de la paleta, que no se tocó.
7. **La medición no usa Inter.** La matriz carga Roboto, más angosta que Inter, desde `test/fixtures/fonts/` (`roboto-regular.ttf`, `roboto-medium.ttf`, `roboto-bold.ttf` y `roboto_license.txt`, copiados del SDK de Flutter 3.47.4). Las fuentes de prueba están versionadas en el repositorio, así que la matriz da las mismas medidas en cualquier máquina y en el CI. Si falta alguna, la matriz falla con "no se pudo cargar Roboto; la matriz no se mide con Ahem". Solo la prueba de piso usa la fuente de prueba por defecto (`AppTypography.useSystemFontForTests`). En todos los casos un desborde en un teléfono real puede diferir unos píxeles. Haría falta cargar Inter en las pruebas o confirmar en un dispositivo físico.
8. **Medidor de ancho de texto duplicado.** Archivos: `lib/presentacion/guardia/detalle_alerta_page.dart` y `lib/presentacion/guardia/widgets/navegacion_guardia.dart` tienen cada uno su propia copia del medidor, en lugar de usar `anchoDeTexto` de `lib/presentacion/comun/widgets/layout_widgets.dart`. No se unificaron para no cambiar medidas ya verificadas. Haría falta reemplazar las dos copias por `anchoDeTexto` y volver a correr la matriz.

## Historial de decisiones

- **01/11/2026 · G-01.** El equipo decidió que el guardia no ve pantalla de
  permisos. La fila del esquema se reemplazó por "La pantalla de inicio de
  sesión y el rechazo de accesos", que sí describe lo que la app hace.
- **02/11/2026 · G-04.** El esquema pide los avisos literales "Fotografía no
  disponible" y "Rumbo no disponible". La app decía "Evidencia incompleta: sin
  foto" y omitía la fila del rumbo; se alineó el código al esquema.
- **02/11/2026 · A-06.** El esquema pide que un periodo sin alertas muestre las
  métricas en cero. El panel mostraba solo un aviso; ahora pinta las tarjetas
  en cero además del aviso.
- **02/11/2026 · A-02.** El esquema pide que la búsqueda devuelva *únicamente
  los guardias cuyo nombre coincide*. La búsqueda también encontraba por correo
  y el campo decía "Buscar por nombre o correo"; se retiró el correo para
  cumplir el criterio al pie de la letra. La normalización de mayúsculas y
  acentos se conserva: el esquema ya no la pide, pero tampoco la prohíbe y
  evita que "hernandez" deje fuera a Hernández.
