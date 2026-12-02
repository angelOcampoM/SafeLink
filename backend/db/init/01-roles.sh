#!/bin/bash
# Docker lo ejecuta UNA SOLA VEZ, al crear el volumen vacío de la base (DB-01).
# Si el volumen ya existe, este script no corre: hay que hacer `docker compose down -v`.
set -euo pipefail

psql -v ON_ERROR_STOP=1 \
     -v mig_pw="$MIGRATOR_PASSWORD" -v app_pw="$APP_PASSWORD" \
     -v DBNAME="$POSTGRES_DB" \
     --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
     -f /safelink/roles.sql
