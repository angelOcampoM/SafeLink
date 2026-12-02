-- Roles de SafeLink con mínimo privilegio (DB-01).
--
-- Por qué: hasta ahora la API se conectaba con el mismo usuario que crea la imagen de
-- Postgres, que es SUPERUSUARIO. Una inyección de SQL o un error en una consulta podía
-- borrar la base entera. Con estos roles, la API no puede hacer DROP, TRUNCATE ni DELETE
-- masivo aunque alguien logre ejecutar SQL arbitrario.
--
-- Se ejecuta UNA VEZ, como administrador del servidor.
-- Variables de psql: mig_pw (contraseña del migrador) y app_pw (contraseña de la API).
-- Variable DBNAME: nombre de la base (en Docker la pasa db/init/01-roles.sh).

-- Quien migra: dueño de las tablas. Sin superusuario: puede cambiar la estructura de ESTA
-- base, no administrar el servidor.
CREATE ROLE safelink_migrator LOGIN PASSWORD :'mig_pw'
  NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION;

-- Quien usa la API en ejecución: solo datos. El CONNECTION LIMIT acota el daño de una fuga
-- de la contraseña y evita que la API agote las conexiones del servidor.
CREATE ROLE safelink_app LOGIN PASSWORD :'app_pw'
  NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION CONNECTION LIMIT 20;

-- PUBLIC es todo rol que exista hoy o se cree mañana; dejarlo con permisos haría inútil el
-- resto del archivo.
REVOKE ALL ON DATABASE :"DBNAME" FROM PUBLIC;
GRANT CONNECT ON DATABASE :"DBNAME" TO safelink_migrator, safelink_app;

ALTER SCHEMA public OWNER TO safelink_migrator;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
-- USAGE deja ver el esquema, no crear en él: por eso un CREATE TABLE de la API falla.
GRANT USAGE ON SCHEMA public TO safelink_app;

-- Lo que cree el migrador DE AQUÍ EN ADELANTE: la API solo lee, inserta y actualiza.
-- Sin esto habría que repetir un GRANT por cada tabla nueva y la primera que se olvidara
-- rompería la API en producción.
ALTER DEFAULT PRIVILEGES FOR ROLE safelink_migrator IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE ON TABLES TO safelink_app;
ALTER DEFAULT PRIVILEGES FOR ROLE safelink_migrator IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO safelink_app;
