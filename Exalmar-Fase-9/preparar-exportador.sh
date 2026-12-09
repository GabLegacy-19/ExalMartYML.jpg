#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
k() { sudo k3s kubectl "$@"; }

NS=${1:-}
BASE=${2:-}
case "$NS" in
  exalmar-dev) SECRET=odoo-db ;;
  exalmar) SECRET=exalmar-secret ;;
  *) printf 'Uso: bash preparar-exportador.sh exalmar-dev|exalmar BASE_ODOO\n' >&2; exit 2 ;;
esac
if [[ ! "$BASE" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ || "$BASE" == postgres || "$BASE" == template[01] ]]; then
  printf 'Indica el nombre de la base de Odoo, con letras, números, guiones, puntos o subrayados.\n' >&2
  exit 2
fi

k -n "$NS" get svc postgres
k -n "$NS" get secret "$SECRET" -o name
PG_SERVER_VERSION=$(k -n "$NS" exec deploy/postgres -c postgres -- sh -ec \
  'export PGPASSWORD="$POSTGRES_PASSWORD"; psql -XAt -v ON_ERROR_STOP=1 -h 127.0.0.1 -U "$POSTGRES_USER" -d postgres -c "SHOW server_version_num"')
if [[ ! "$PG_SERVER_VERSION" =~ ^15[0-9]{4}$ ]]; then
  printf 'El exportador usa PostgreSQL 15. Versión numérica efectiva: %s\n' "$PG_SERVER_VERSION" >&2
  exit 1
fi
k -n "$NS" create configmap fase9-pg-dump --from-file=pg-dump.sh --dry-run=client -o yaml | k apply -f -
sed -e "s/NAMESPACE_FASE9/$NS/g" -e "s/SECRET_FASE9/$SECRET/g" -e "s/BASE_FASE9/$BASE/g" \
  k8s/pg-export.yaml | k apply -f -
k -n "$NS" wait --for=condition=Ready pod/fase9-pg-export --timeout=180s
k -n "$NS" exec fase9-pg-export -c exportador -- psql -XAt -v ON_ERROR_STOP=1 -c 'SELECT current_database()'
