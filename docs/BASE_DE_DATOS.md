# Base de datos: roles de mínimo privilegio y base administrada

**DB-01.** Cómo arrancar la base con tres roles separados y cómo pasarla a un servicio
administrado en la nube.

## Por qué

Hasta DB-01 la API se conectaba con el mismo usuario que crea la imagen de Postgres, y esa
imagen lo crea como **superusuario**. Una inyección de SQL, o un error en una consulta,
podía borrar la base entera. Ahora la API corre con un rol que no puede hacer `DROP`,
`TRUNCATE` ni `DELETE` masivo, aunque alguien consiga ejecutar SQL arbitrario.

| Rol | Quién lo usa | Puede |
|---|---|---|
| `safelink_admin` | Docker, al crear la base; la base de pruebas | Todo. La app nunca se conecta con él |
| `safelink_migrator` | `prisma migrate`, semilla, `demo:reset` | Dueño de las tablas: crear, alterar y borrar estructura |
| `safelink_app` | **La API en ejecución** | `SELECT`, `INSERT`, `UPDATE`. `DELETE` solo en `device_tokens` |

Dos afinaciones sobre el permiso general:

- **`DELETE` solo en `device_tokens`.** Es el único borrado que necesita la API: un token
  deja de ser válido cuando FCM lo rechaza. Los guardias se dan de baja de forma lógica
  (`isActive = false`) y los refresh tokens se revocan con `UPDATE`.
- **Sin `UPDATE` en `alert_status_history`.** Esa tabla es la evidencia de qué pasó en una
  emergencia y quién la atendió: solo se agrega, nunca se reescribe.

## Archivos

| Archivo | Qué hace |
|---|---|
| `backend/db/roles.sql` | Crea los dos roles y los permisos por defecto. Se corre una vez, como administrador |
| `backend/db/init/01-roles.sh` | Docker lo ejecuta al crear el volumen vacío. Debe guardarse con saltos de línea **LF** (lo fija `.gitattributes`) |
| `backend/prisma/migrations/20261202120000_permisos_minimos/` | Las dos afinaciones de arriba. Lleva `IF EXISTS`: en CI el rol no existe y la migración no hace nada |

## Arrancar en limpio (local, con Docker)

> ⚠️ `down -v` **borra el volumen** de la base. Es necesario: el script de roles solo corre
> cuando el volumen está vacío. Son datos de demostración y la semilla los repone.

```bash
cd backend && docker compose down -v && docker compose up -d db
```

Espera a que `docker compose ps` diga `healthy`, y entonces:

```bash
npm run db:deploy && npm run db:seed
```

La base de pruebas va aparte y con el administrador, porque las pruebas la crean y la
destruyen entera:

```bash
npm run db:test:create && npm run db:test:deploy
```

Y la API, que toma `DATABASE_URL` (el rol limitado):

```bash
npm run dev
```

Para reiniciar los datos de la demo hay que usar al dueño de las tablas, no a la API:

```bash
MIGRATE_DATABASE_URL="$MIGRATE_DATABASE_URL" DATABASE_URL="$MIGRATE_DATABASE_URL" npm run demo:reset
```

## Variables en `backend/.env`

Las contraseñas van **sin** caracteres especiales (`@ : / # ? %`) o hay que codificarlas en
la URL. Ver `backend/.env.example`; lo esencial:

- `POSTGRES_USER` / `POSTGRES_PASSWORD` — administrador, solo Docker y la base de pruebas.
- `MIGRATOR_PASSWORD` y `APP_PASSWORD` — los lee `db/init/01-roles.sh` al crear el volumen.
- `DATABASE_URL` — **rol limitado**. Es la que usa la API.
- `MIGRATE_DATABASE_URL` — **dueño de las tablas**. La usa el CLI de Prisma. Si se deja
  vacía, Prisma cae a `DATABASE_URL` y todo funciona como antes de DB-01.
- `DATABASE_URL_TEST` — base separada, con el administrador.

`scripts/db-test.mjs` pasa `MIGRATE_DATABASE_URL` apuntando a la base de pruebas. Sin eso,
`npm run db:test:reset` migraría o reiniciaría **la base real**.

## Base administrada en la nube

Sirve cualquier PostgreSQL 16 (Neon, Supabase, Railway, Render, Azure, RDS).

1. Crea la instancia y una base `safelink`. Guarda la URL de administrador que te dé el
   proveedor: se usa solo en el paso 2.
2. Crea los roles con el mismo archivo:

```bash
psql "<URL-ADMIN-DEL-PROVEEDOR>" -v ON_ERROR_STOP=1 -v mig_pw="<pw-migrador>" -v app_pw="<pw-app>" -v DBNAME="safelink" -f backend/db/roles.sql
```

Si responde `must be member of role "safelink_migrator"`, ejecuta antes, con el mismo
administrador: `GRANT safelink_migrator TO CURRENT_USER;`

3. Aplica las migraciones con el migrador y la conexión **directa** — Prisma Migrate no
   funciona a través de un *pooler*:

```bash
cd backend && MIGRATE_DATABASE_URL="postgresql://safelink_migrator:<pw>@<host-directo>:5432/safelink?sslmode=require" npx prisma migrate deploy
```

4. En el panel del proveedor de hosting de la API (no en el repo) define `NODE_ENV`,
   `JWT_SECRET` y `DATABASE_URL` con el **rol de la app** y `?sslmode=require`. Si el
   proveedor ofrece *pooler*, úsalo aquí: el backend usa bloqueos dentro de transacciones,
   que funcionan en modo transacción.
5. Despliega la API con `https://` y pon esa URL en `config/prod.json`. Hasta entonces la
   APK de release arranca en modo simulado (ver `lib/datos/url_api.dart`).

## Cómo demostrarlo

`docker compose exec` entra por socket local y no pide contraseña, pero **los permisos del
rol se aplican igual**.

Ninguno de los dos roles de la app debe ser superusuario (las tres columnas en `f`):

```bash
docker compose exec db psql -U safelink_admin -d safelink -c "SELECT rolname, rolsuper, rolcreatedb, rolcreaterole FROM pg_roles WHERE rolname LIKE 'safelink%' ORDER BY 1;"
```

Lo que **debe funcionar**:

```bash
docker compose exec db psql -U safelink_app -d safelink -c "SELECT count(*) FROM users;"
```

Lo que **debe fallar**. Salida verificada el 02/12/2026 contra PostgreSQL 16 con este
mismo `roles.sql` y todas las migraciones aplicadas:

| Comando | Error esperado |
|---|---|
| `DELETE FROM alerts;` | `permission denied for table alerts` |
| `TRUNCATE alerts;` | `permission denied for table alerts` |
| `DROP TABLE users;` | `must be owner of table users` |
| `CREATE TABLE x (i int);` | `permission denied for schema public` |
| `CREATE ROLE hacker;` | `permission denied to create role` |
| `UPDATE alert_status_history SET alert_id = alert_id;` | `permission denied for table alert_status_history` |

Los permisos tabla por tabla:

```bash
docker compose exec db psql -U safelink_admin -d safelink -c "\dp"
```

`safelink_app` debe tener `arw` (insert/select/update) en las tablas, `ar` en
`alert_status_history` y `arwd` solo en `device_tokens`.

## Si a la API le falta un permiso

Sale en el log del backend como `permission denied for table <nombre>`. Ese mensaje dice
exactamente qué `GRANT` falta. Agrégalo en una **migración nueva** (no edites la anterior),
con el mismo `IF EXISTS`.

## CI

`.github/workflows/calidad.yml` no cambia: usa su propio PostgreSQL efímero con
superusuario, y la migración de permisos no hace nada cuando `safelink_app` no existe.
