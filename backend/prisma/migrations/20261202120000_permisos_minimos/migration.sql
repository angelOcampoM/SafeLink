-- Permisos mínimos para el rol de la API (safelink_app) — DB-01.
--
-- Los GRANT por defecto de db/roles.sql dan SELECT/INSERT/UPDATE en todas las tablas.
-- Aquí se afinan las dos excepciones.
--
-- El IF EXISTS es necesario: en CI y en las pruebas locales la base se crea con un
-- superusuario y el rol safelink_app no existe. Sin la guarda, cada `migrate deploy`
-- fallaría en el pipeline.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'safelink_app') THEN
    -- Único borrado que necesita la API: un token de dispositivo deja de ser válido cuando
    -- FCM lo rechaza. Todo lo demás se da de baja de forma lógica (isActive = false) o se
    -- revoca con UPDATE (refresh_tokens).
    GRANT DELETE ON device_tokens TO safelink_app;

    -- La bitácora de estados de alerta es de SOLO AGREGAR: es la evidencia de qué pasó en
    -- una emergencia y quién la atendió. Ni la API debe poder reescribirla.
    REVOKE UPDATE ON alert_status_history FROM safelink_app;
  END IF;
END
$$;
