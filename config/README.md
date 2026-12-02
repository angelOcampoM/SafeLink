# Ambientes

Se eligen con `--dart-define-from-file`. Son tres:

| Ambiente | Archivo | Comando | Para qué |
|---|---|---|---|
| **Dev** | `dev.json` | `flutter run --debug --dart-define-from-file=config/dev.json` | Backend local en la misma computadora. En teléfono necesita `adb reverse tcp:3000 tcp:3000` |
| **QA / LAN** | `qa.json` | `flutter run --debug --dart-define-from-file=config/qa.json` | Teléfono de otra persona contra tu backend, por la red local, sin cable. **Edita la IP** y arranca el backend con `API_BIND=0.0.0.0` |
| **Producción** | `prod.json` | `flutter build apk --release --dart-define-from-file=config/prod.json` | APK firmada para entregar |

Sin ningún `--dart-define-from-file` la app corre **en memoria**, con datos simulados y sin
backend. Es el modo de la guía de estilos y de las pruebas.

## ⚠️ `prod.json` tiene `API_URL` vacía a propósito

Mientras esté vacía, **la APK de release arranca en modo simulado**: se ve completa y
funciona, pero no habla con ningún backend. Para que use la nube hay que desplegar la API
y poner aquí su URL:

```json
{ "API_URL": "https://tu-api.ejemplo.com/api/v1", "USAR_NUBE": "true" }
```

**Tiene que ser `https://`.** En release y en profile la app rechaza cualquier `http://` y
se queda en modo simulado (`lib/datos/url_api.dart`). Eso es deliberado: un APK que mande
ubicaciones de emergencia en claro por la red sería peor que uno que no mande nada. Hoy
solo queda el aviso en el log (`API_URL ignorada…`), que no se ve en un APK de release: si
entregas la APK, **comprueba antes que llega al backend** iniciando sesión con una cuenta
que solo exista en la base.

## Por qué QA usa `http://` y producción no

QA corre en `--debug`, donde sí se acepta `http://` por la LAN. Es para probar en un
teléfono real sin desplegar nada. No sirve para entregar: un build de debug no está
firmado con la llave del proyecto ni optimizado.
