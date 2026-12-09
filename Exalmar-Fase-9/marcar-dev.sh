#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
MARCA=${1:-}
if [[ ! "$MARCA" =~ ^[a-zA-Z0-9_-]+$ ]]; then
  printf 'Uso: bash marcar-dev.sh MARCA_SIN_ESPACIOS\n' >&2
  exit 2
fi

sudo k3s kubectl -n exalmar-dev exec -i fase9-pg-export -c exportador -- \
  psql -X -v ON_ERROR_STOP=1 -v "marca=$MARCA" <<'SQL'
BEGIN;
CREATE SCHEMA IF NOT EXISTS fase9_evidencia;
CREATE TABLE IF NOT EXISTS fase9_evidencia.marcas (
  nombre text PRIMARY KEY,
  creada timestamptz NOT NULL DEFAULT now()
);
INSERT INTO fase9_evidencia.marcas (nombre) VALUES (:'marca') ON CONFLICT DO NOTHING;
SELECT nombre, creada AT TIME ZONE 'UTC' AS creada_utc
FROM fase9_evidencia.marcas
WHERE nombre = :'marca';
COMMIT;
SQL
