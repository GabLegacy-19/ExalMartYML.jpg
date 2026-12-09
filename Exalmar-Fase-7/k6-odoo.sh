#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

base=${1:-}
rps=${2:-}
duracion=${3:-}
nodo=${K6_NODO:-control}

if [[ ! "$base" =~ ^[a-zA-Z0-9_.-]+$ || "$base" == postgres ||
      ! "$rps" =~ ^([1-9]|[12][0-9]|30)$ || ! "$duracion" =~ ^(1m|2m|5m)$ ]]; then
  printf 'Uso: bash k6-odoo.sh BASE_DEV RPS DURACION. RPS 1-30 y duración 1m, 2m o 5m.\n' >&2
  exit 1
fi

if [[ ! "$nodo" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]]; then
  printf 'K6_NODO debe ser el hostname Kubernetes de un nodo.\n' >&2
  exit 1
fi

k() { sudo k3s kubectl "$@"; }

k apply -f 00-laboratorio.yaml

en_curso=$(k -n exalmar-carga get jobs -o json | python3 -c '
import json
import sys

for job in json.load(sys.stdin)["items"]:
    name = job["metadata"]["name"]
    conditions = job.get("status", {}).get("conditions", [])
    finished = any(c["status"] == "True" and c["type"] in ("Complete", "Failed")
                   for c in conditions)
    if name.startswith("k6-odoo-") and not finished:
        print(name)
')
if [[ -n "$en_curso" ]]; then
  printf 'Ya hay Jobs de Odoo pendientes o en curso:\n%s\n' "$en_curso" >&2
  printf 'Espera su estado final o cancela el Job anterior antes de repetir.\n' >&2
  exit 1
fi

k get nodes -l "kubernetes.io/hostname=$nodo" -o name | {
  if ! read -r nodo_encontrado || [[ -z "$nodo_encontrado" ]]; then
    printf 'Ningún nodo coincide con kubernetes.io/hostname=%s.\n' "$nodo" >&2
    exit 1
  fi
}
k -n exalmar-carga create configmap exalmar-k6 --from-file=k6/carga.js \
  --dry-run=client -o yaml | k apply -f -

mkdir -p resultados
job=$(sed -e "s/__BASE__/$base/g" -e "s/__RPS__/$rps/g" \
  -e "s/__DURACION__/$duracion/g" -e "s/__NODO__/$nodo/g" k6/odoo-job.yaml |
  k create -f - -o jsonpath='{.metadata.name}')

log="resultados/$job.txt"

cancelar() {
  trap '' INT TERM
  printf '\nCancelando %s. Se conservan los logs locales en %s.\n' "$job" "$log"
  if ! k -n exalmar-carga delete job "$job" --ignore-not-found \
    --cascade=foreground --timeout=60s; then
    printf 'No se confirmó la cancelación de %s. Revisa el Job antes de repetir.\n' "$job" >&2
  fi
  exit 130
}
trap cancelar INT TERM

printf 'Job: %s | Nodo: %s | Inicio (UTC): %s | Objetivo: %s iteraciones/s durante %s\n' \
  "$job" "$nodo" "$(date -u +%FT%TZ)" "$rps" "$duracion" | tee "$log"
if ! k -n exalmar-carga logs -f "job/$job" --pod-running-timeout=180s 2>&1 | tee -a "$log"; then
  printf 'Se interrumpió el seguimiento. Revisa si el Job %s sigue en ejecución.\n' "$job" >&2
  exit 1
fi

for ((intento=0; intento<30; intento++)); do
  estado=$(k -n exalmar-carga get job "$job" \
    -o 'jsonpath={range .status.conditions[?(@.status=="True")]}{.type}{" "}{end}')
  case " $estado " in
    *" Complete "*|*" Failed "*) break ;;
  esac
  sleep 2
done

trap - INT TERM
printf 'Estado del Job: %s | Fin del seguimiento (UTC): %s\n' \
  "${estado:-sin estado final}" "$(date -u +%FT%TZ)" | tee -a "$log"
k -n exalmar-carga get job "$job" -o wide | tee -a "$log"
case " $estado " in
  *" Complete "*) exit 0 ;;
  *) exit 1 ;;
esac
