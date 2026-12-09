#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

k() { sudo k3s kubectl "$@"; }

if [[ ${1:-} == --listar ]]; then
  k -n exalmar-dev exec deploy/postgres -- sh -c \
    'exec psql -U "$POSTGRES_USER" -d postgres -Atc "SELECT datname FROM pg_database WHERE datistemplate = false ORDER BY 1"'
  exit 0
fi

db_name=${1:-}
if [[ ! "$db_name" =~ ^[A-Za-z0-9_.-]+$ || "$db_name" == postgres ]]; then
  printf 'Uso: bash negocio.sh NOMBRE_BASE_ODOO_DEV. Para ver las bases: bash negocio.sh --listar\n' >&2
  exit 1
fi

psql_dev() {
  k -n exalmar-dev exec -i deploy/postgres -- sh -c \
    'exec psql -X -q -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$1" -f -' sh "$db_name"
}

k -n monitoring get svc monitor-grafana >/dev/null

# Si Ventas no está instalado, aborta antes de crear el usuario y el datasource.
printf '%s\n' \
  'SELECT date_order, state FROM public.sale_order LIMIT 0;' \
  'SELECT create_uid, create_date FROM public.res_users_log LIMIT 0;' \
  'SELECT user_id, last_presence FROM public.bus_presence LIMIT 0;' | psql_dev

monitor_password=$(openssl rand -hex 24)
private_dir=$(mktemp -d)
trap 'rm -f -- "$private_dir/exalmar-odoo-dev.yaml" && rmdir -- "$private_dir"' EXIT

{
  printf '\\set monitor_password %s\n' "$monitor_password"
  cat sql/indicadores.sql
} | psql_dev

cat > "$private_dir/exalmar-odoo-dev.yaml" <<EOF
apiVersion: 1
datasources:
  - name: Odoo Desarrollo
    uid: exalmar-odoo-dev
    type: grafana-postgresql-datasource
    access: proxy
    url: postgres.exalmar-dev.svc:5432
    user: grafana_exalmar_dev
    editable: false
    jsonData:
      database: "$db_name"
      sslmode: disable
      postgresVersion: 1500
      maxOpenConns: 3
      maxIdleConns: 1
    secureJsonData:
      password: "$monitor_password"
EOF
unset monitor_password

k -n monitoring create secret generic exalmar-odoo-dev \
  --from-file="$private_dir/exalmar-odoo-dev.yaml" --dry-run=client -o yaml |
  k apply --server-side --field-manager=exalmar-monitor -f -
k -n monitoring label secret exalmar-odoo-dev grafana_datasource=1 --overwrite

printf 'SELECT * FROM exalmar_observabilidad.resumen;\n' | psql_dev
