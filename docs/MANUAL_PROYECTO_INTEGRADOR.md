# Manual del proyecto integrador — SafeLink

**Servicio de respuesta de seguridad privada bajo demanda**
Desarrollo Móvil · UTEZ · Versión `1.0.0+2`

---

## 1. Qué es SafeLink

Una persona en riesgo pulsa un botón y un guardia de seguridad privada cercano recibe la
alerta con su ubicación, una foto del entorno y el rumbo. El guardia la acepta, se dirige al
lugar y marca su llegada; la persona confirma que fue atendida. Si nadie responde a tiempo, la
alerta **escala** sola a un administrador.

El proyecto son **dos aplicaciones**:

| | |
|---|---|
| **App móvil** | Flutter, tres capas (dominio · datos · presentación) con MVVM |
| **Backend** | Node 24, Fastify, Prisma y PostgreSQL · 38 rutas |

### Los tres roles

| Rol | Qué hace |
|---|---|
| **Usuario protegido** | Envía alertas y sigue la atención en tiempo real |
| **Guardia** | Recibe las alertas de su zona y turno, las acepta y marca su llegada |
| **Administrador** | Gestiona guardias, revisa métricas y resuelve las alertas escaladas |

---

## 2. Arquitectura

La regla que organiza todo el código es una sola:

```
presentacion  →  datos  →  dominio
```

- **dominio** no depende de nadie: ni de Flutter, ni de la red, ni de la base de datos. Son las
  reglas del negocio en Dart puro.
- **datos** conoce el dominio y resuelve de dónde vienen las cosas (memoria o API).
- **presentación** solo habla con su ViewModel, y el ViewModel con el repositorio.

No es una regla escrita en un documento y ya: **hay una prueba que la verifica** leyendo los
`import` de cada archivo (`test/arquitectura_test.dart`). Si alguien la rompe, el CI se pone
rojo.

### Arranque de la aplicación

`lib/main.dart` es el único archivo que conoce las implementaciones concretas. Ahí se decide
si la app corre con datos en memoria o contra el backend real, y si los sensores son los
simulados o los del teléfono.

![Arranque de la aplicación](img/manual/C01_arranque_app.png)

### Navegación según el rol

El router decide a dónde va cada quien al iniciar sesión, y protege las rutas: un guardia no
puede entrar a las pantallas del administrador escribiendo la URL.

![Redirección según rol y sesión](img/manual/C02_navegacion_por_rol.png)

### El modelo de la alerta

Una alerta pasa por una secuencia de estados, y el método de disparo queda registrado.

![Estados de alerta y métodos de disparo](img/manual/C03_estados_alerta.png)

![Modelo Alerta en la app](img/manual/C04_modelo_alerta_app.png)

---

## 3. Reglas de negocio

Viven en `lib/dominio/`, son Dart puro y cada una tiene su prueba. Se pueden ejecutar sin
teléfono, sin red y sin base de datos.

### Transiciones de la alerta

No cualquier cambio de estado es válido: una alerta cerrada no vuelve a estar activa, y solo
el guardia asignado puede marcar la llegada.

![Transiciones y validaciones de la alerta](img/manual/C05_transiciones_alerta.png)

### Geocerca

El botón «Llegué» no se habilita por confianza: se calcula la distancia real entre el guardia
y la alerta con la fórmula de Haversine, y solo se permite dentro del radio.

![Distancia y geocerca para la llegada](img/manual/C06_geocerca.png)

### Prioridad de las alertas

El guardia no ve una lista cualquiera: las alertas se ordenan por urgencia y cercanía.

![Orden de alertas del guardia](img/manual/C07_prioridad_alertas.png)

---

## 4. Funciones principales de la app

### Inicio de sesión

![Lógica de inicio de sesión](img/manual/C08_inicio_sesion.png)

### Los métodos de disparo

Hay tres formas de enviar una alerta, y cada una resuelve un problema distinto. Están
implementadas con el patrón **Strategy**: cada método decide por su cuenta cuándo enviar, sin
una cadena de `if` dentro del ViewModel.

**Toque con cuenta regresiva** — da unos segundos para cancelar si fue sin querer.

![Toque con cuenta regresiva](img/manual/C09_disparo_toque.png)

**Mantener presionado** — para enviar con intención, con una zona para descartar.

![Mantener presionado y descartar](img/manual/C10_disparo_mantener.png)

El tercero, el **doble clic de volumen**, funciona con la pantalla apagada y bloqueada. Se
explica aparte en la sección 7.

### Captura de evidencia

Al disparar, la app toma una foto, la ubicación y el rumbo **a la vez**. Si alguno falla, la
alerta sale igual marcada como evidencia incompleta: una alerta de pánico no se pierde porque
la cámara tardó.

![Captura de evidencia](img/manual/C11_captura_evidencia.png)

### Ubicación real

![Lectura de ubicación GPS](img/manual/C12_ubicacion_gps.png)

### Comunicación con la API

Todas las peticiones pasan por un solo punto, que se encarga de los tokens, de reintentar una
vez tras un 401 y de traducir los errores de red.

![Peticiones HTTP a la API](img/manual/C13_peticiones_api.png)

### Resguardo de la sesión

El *refresh token* es la llave de la sesión: con él se piden accesos nuevos indefinidamente.
Por eso **no** se guarda en texto plano, sino en el almacenamiento seguro del sistema
(Keystore en Android), cifrado con una llave que no sale del hardware.

![Almacenamiento de la sesión](img/manual/C14_almacen_tokens.png)

---

## 5. El backend

### Modelo de datos

![Modelo Alert en la base de datos](img/manual/C15_bd_modelo_alerta.png)

Las reglas que Prisma no sabe expresar —por ejemplo, que una alerta cerrada tenga fecha de
cierre, o que un guardia atienda una sola alerta a la vez— están como restricciones `CHECK` en
el SQL de las migraciones, así que las garantiza la base de datos y no el código.

### Autenticación

![Autenticación en la API](img/manual/C16_autenticacion_api.png)

### Permisos por ruta

El control de acceso **no** está repartido por los controladores: hay una tabla central que
dice qué rol puede llamar a cada ruta, y lo que no está en la tabla se niega por defecto.

![Permisos por ruta](img/manual/C17_permisos_por_rol.png)

Esa tabla tiene su propia prueba, que recorre las 38 rutas con cada rol y comprueba que cada
uno recibe lo que le toca y un 403 en lo demás.

### Crear una alerta

![Ruta para crear una alerta](img/manual/C18_ruta_crear_alerta.png)

### Priorización en el servidor

![Priorización en el servidor](img/manual/C19_prioridad_backend.png)

---

## 6. Recorrido por la aplicación

Todas las capturas siguientes están tomadas **contra el backend real**, con datos de
PostgreSQL. No son maquetas ni datos simulados.

### Acceso

| | |
|---|---|
| ![Login](img/manual/I01_login.png) | ![Registro](img/manual/I02_registro.png) |
| **Inicio de sesión** | **Crear cuenta.** Solo los usuarios protegidos pueden registrarse por su cuenta; a los guardias los da de alta el administrador |

### Usuario protegido

Al terminar el registro, la app explica para qué necesita cada permiso **antes** de pedirlos.

![Permisos](img/manual/I03_permisos.png)

| | |
|---|---|
| ![Inicio](img/manual/I04_usuario_inicio.png) | ![Cuenta regresiva](img/manual/I05_cuenta_regresiva.png) |
| **Pantalla de inicio** con el botón de alerta | **Cuenta regresiva**: hay segundos para cancelar |

Una vez enviada, la persona sigue la atención paso a paso:

| | | |
|---|---|---|
| ![Buscando guardia](img/manual/I07_buscando_guardia.png) | ![Guardia asignado](img/manual/I08_guardia_asignado.png) | ![Guardia llegó](img/manual/I09_guardia_llego.png) |
| **Buscando guardia** | **Guardia asignado**, con tiempo estimado de llegada | **El guardia llegó**: aparece «Ya fui atendido» |

| | |
|---|---|
| ![Historial](img/manual/I10_usuario_historial.png) | ![Configuración](img/manual/I11_configuracion.png) |
| **Historial** de alertas propias | **Configuración**, donde se activa el doble clic de volumen |

Si alguien envía demasiadas falsas alarmas, la cuenta se bloquea temporalmente. El bloqueo lo
levanta un administrador.

![Cuenta bloqueada](img/manual/I12_cuenta_bloqueada.png)

### Guardia

| | |
|---|---|
| ![Inicio del guardia](img/manual/I13_guardia_inicio.png) | ![Listado de alertas](img/manual/I14_listado_alertas.png) |
| **Inicio**: estado del turno | **Alertas disponibles**, ordenadas por prioridad |

| | |
|---|---|
| ![Detalle de la alerta](img/manual/I16_detalle_alerta.png) | ![Navegación](img/manual/I17_navegacion.png) |
| **Detalle**: ubicación, foto y datos de contacto | **Navegación** hacia el lugar, tras aceptar |

| | |
|---|---|
| ![Historial del guardia](img/manual/I19_guardia_historial.png) | ![Fuera de turno](img/manual/I20_fuera_de_turno.png) |
| **Historial** con sus métricas | **Fuera de turno**: no recibe alertas |

### Administrador

![Panel general](img/manual/I21_admin_panel.png)

El **panel** muestra las métricas del periodo elegido: alertas totales, tiempos promedio de
aceptación y de llegada, porcentaje sin respuesta y cerradas con confirmación.

| | |
|---|---|
| ![Listado de guardias](img/manual/I22_guardias_listado.png) | ![Alta y edición](img/manual/I23_guardia_alta_edicion.png) |
| **Guardias** registrados | **Alta y edición** de un guardia |

| | |
|---|---|
| ![Turno y cobertura](img/manual/I24_turno_cobertura.png) | ![Métricas por guardia](img/manual/I25_metricas_guardia.png) |
| **Turno y zona de cobertura**: decide qué alertas le llegan | **Métricas** individuales |

Cuando nadie acepta una alerta a tiempo, o el usuario no confirma la atención, la alerta
**escala** sola y aparece aquí:

| | |
|---|---|
| ![Escaladas](img/manual/I26_escaladas.png) | ![Detalle de escalada](img/manual/I27_detalle_escalada.png) |
| **Bandeja de escaladas** | **Detalle**, donde se resuelve con una nota |

| | |
|---|---|
| ![Historial](img/manual/I28_admin_historial.png) | ![Detalle](img/manual/I29_detalle_alerta_admin.png) |
| **Historial** con filtros por fecha, guardia, usuario y estado | **Detalle** de cualquier alerta |

![Usuarios bloqueados](img/manual/I30_usuarios_bloqueados.png)

**Usuarios bloqueados** por falsas alarmas. Al desbloquear se reinicia también el contador: si
no, la siguiente falsa alarma volvería a pasar el límite de inmediato.

---

## 7. Disparo sin desbloquear el teléfono

El tercer método de disparo es el **doble clic del botón de volumen**, y funciona con el
teléfono bloqueado y la pantalla apagada. Es el caso de uso más importante del producto: quien
está en riesgo rara vez puede desbloquear el teléfono y buscar una app.

Está resuelto con un servicio de accesibilidad de Android, y hacerlo funcionar de verdad
requirió cuatro correcciones que **ninguna prueba automática podía detectar**, porque todas
viven en la frontera con el sistema operativo:

1. La preferencia no sobrevivía a que Android reiniciara el proceso de la app.
2. Con la pantalla apagada el sistema se queda las teclas: hubo que observar el **valor** del
   volumen en vez del evento de tecla.
3. Las teclas mueven el volumen del **timbre**, no el de música.
4. Una app en segundo plano no puede abrir pantallas: hace falta una notificación de pantalla
   completa, como las llamadas.

El detalle de cada una está en `DECISIONES.md` (D53). Se encontraron en la primera prueba con
un teléfono físico, con todas las pruebas automáticas en verde. Es el mejor argumento a favor
del criterio «probada en dispositivo físico» que el equipo puso en su definición de
terminado: ninguna otra cosa las habría encontrado.

---

## 8. Firma y empaquetado

Cubierto en dos documentos aparte:

- **[`MANUAL_FIRMA_Y_EMPAQUETADO.md`](MANUAL_FIRMA_Y_EMPAQUETADO.md)** — por qué se firma una
  app, versionado, keystore, APK frente a AAB, ambientes y resguardo de credenciales.
- **[`FIRMA_Y_EMPAQUETADO.md`](FIRMA_Y_EMPAQUETADO.md)** — el procedimiento técnico con los
  comandos exactos.

---

## 9. Cómo ejecutarlo

La app arranca sola, con datos de demostración y sin backend:

```bash
flutter pub get
flutter run
```

Para ejecutarla **contra el backend real**, que es como están tomadas las capturas de la
sección 6, los pasos están en **[`CONEXION_DISPOSITIVO.md`](CONEXION_DISPOSITIVO.md)**, sección 0.

> ⚠️ Tiene que ser una compilación **debug**. En release la app rechaza `http://` y se vuelve
> al modo simulado **sin avisar**: parecería funcionar mientras muestra datos falsos.

---

## 10. Calidad

| | |
|---|---|
| Pruebas de la app | **956** |
| Pruebas unitarias del backend | **568** |
| Pruebas de integración del backend | Contra un PostgreSQL real; las ejecuta CI en cada *pull request* |
| Rutas implementadas | **38 de 38** |
| Casos del plan de pruebas | **136**, de los que **124** están cubiertos |

Las cifras de pruebas se comprobaron ejecutándolas el 29/11/2026, no se copiaron de otro
documento.

Cada *pull request* hacia `develop` ejecuta el análisis estático y las pruebas de los dos
proyectos; si algo falla, no se fusiona.

### Documentación relacionada

| Documento | Qué contiene |
|---|---|
| `HISTORIAS_DE_USUARIO.md` | U-01…U-09, G-01…G-07, A-01…A-08 con sus criterios |
| `PLAN_DE_PRUEBAS.md` | Los 136 casos y qué prueba cubre cada uno |
| `API_CONTRATO.md` | Las 38 rutas, sus cuerpos y sus errores |
| `MODELO_DATOS.md` | Tablas, relaciones y restricciones |
| `PERMISOS.md` | Qué rol puede llamar a qué |
| `DECISIONES.md` | D1…D60: cada decisión de diseño y por qué se tomó |

---

## 11. Lo que no está terminado

| Pendiente | Por qué |
|---|---|
| **Mapa de cobertura del administrador** (A-03) | El mapa del guardia (G-04, G-06) ya es real, con `flutter_map` y teselas de OpenStreetMap (D58); la pantalla de cobertura del administrador sigue mostrando un marcador de posición con los mismos datos. El servidor público de OpenStreetMap solo sirve para demostración |
| **Aviso push al guardia** (G-02) | El código ya existe (FCM, D56–D60), pero falta el proyecto de Firebase: `google-services.json` y la cuenta de servicio del backend no se versionan. No se ha probado contra FCM real (D43) |
| **App de iOS** | No existe el proyecto; el atajo de volumen con pantalla bloqueada tampoco sería posible ahí (limitación de Apple) |

Tres capturas quedaron fuera de este manual porque dependen de esos puntos o de una
coordinación en vivo entre dos cuentas: la zona de descarte al mantener presionado, la llegada
de una alerta en tiempo real a la pantalla del guardia y el botón «Llegué» habilitado por
cercanía real.

Los **12 casos** del plan de pruebas marcados como no automatizables dependen de los mismos
puntos o requieren un dispositivo físico. Están registrados como prueba manual pendiente, con
su motivo, y **no** como pruebas fallidas: dejarlos en rojo para siempre no diría nada.
