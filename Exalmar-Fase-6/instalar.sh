#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

k() { sudo k3s kubectl "$@"; }
h() { helm --kubeconfig /etc/rancher/k3s/k3s.yaml "$@"; }

if ! command -v helm >/dev/null; then
  printf 'Instala Helm en Control antes de continuar.\n' >&2
  exit 1
fi

# Un kubeconfig de solo lectura para el usuario puede no estar disponible.
if [[ ! -r /etc/rancher/k3s/k3s.yaml ]]; then
  h() { sudo helm --kubeconfig /etc/rancher/k3s/k3s.yaml "$@"; }
fi

k get node control worker1 worker2
k wait --for=condition=Ready node/control node/worker1 node/worker2 --timeout=30s
k -n exalmar-dev get svc odoo postgres
k get storageclass
if ! k get storageclass -o json | python3 -c '
import json, sys
classes = json.load(sys.stdin)["items"]
sys.exit(0 if any(c["metadata"].get("annotations", {}).get(
    "storageclass.kubernetes.io/is-default-class") == "true" for c in classes) else 1)
'; then
  printf 'Se requiere una StorageClass predeterminada para los volúmenes de monitoreo.\n' >&2
  exit 1
fi

if h list -A -o json | python3 -c '
import json, sys
sys.exit(0 if any("rancher-monitoring" in x["chart"] or (
    x["chart"].startswith("kube-prometheus-stack-") and
    (x["name"], x["namespace"]) != ("monitor", "monitoring")
) for x in json.load(sys.stdin)) else 1)
'; then
  printf 'Ya existe un stack de monitoreo Helm. Revisa su nombre y namespace antes de instalar otro.\n' >&2
  exit 1
fi

h repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update
h repo add grafana-community https://grafana-community.github.io/helm-charts --force-update
h repo add grafana https://grafana.github.io/helm-charts --force-update
h repo update

chart_version() {
  h search repo "$1" -o json | python3 -c '
import json, sys
match = next((c for c in json.load(sys.stdin) if c["name"] == sys.argv[1]), None)
if match is None:
    sys.exit("Chart no disponible: " + sys.argv[1])
print(match["version"])
' "$1"
}

if [[ -f charts.local.env ]]; then
  # Versiones guardadas en la primera ejecución.
  mapfile -t chart_versions < charts.local.env
  if [[ ${#chart_versions[@]} != 4 ]]; then
    printf 'charts.local.env debe contener las cuatro versiones, una por línea.\n' >&2
    exit 1
  fi
else
  stack_version=$(chart_version prometheus-community/kube-prometheus-stack)
  loki_version=$(chart_version grafana-community/loki)
  blackbox_version=$(chart_version prometheus-community/prometheus-blackbox-exporter)
  alloy_version=$(chart_version grafana/alloy)
  chart_versions=("$stack_version" "$loki_version" "$blackbox_version" "$alloy_version")
  printf '%s\n' "${chart_versions[@]}" > charts.local.env
fi

h upgrade --install monitor prometheus-community/kube-prometheus-stack \
  --version "${chart_versions[0]}" -n monitoring --create-namespace \
  -f helm/monitor.yaml --wait --timeout 10m

k wait --for=condition=Established crd/probes.monitoring.coreos.com \
  crd/prometheusrules.monitoring.coreos.com --timeout=120s

h upgrade --install loki grafana-community/loki \
  --version "${chart_versions[1]}" -n monitoring \
  -f helm/loki.yaml --wait --timeout 10m

h upgrade --install blackbox prometheus-community/prometheus-blackbox-exporter \
  --version "${chart_versions[2]}" -n monitoring --set fullnameOverride=blackbox \
  --wait --timeout 5m

h upgrade --install alloy grafana/alloy \
  --version "${chart_versions[3]}" -n monitoring -f helm/alloy.yaml \
  --set-file alloy.configMap.content=helm/odoo.alloy --wait --timeout 5m

k apply -f k8s/sonda.yaml -f k8s/loki-datasource.yaml
h list -n monitoring
k -n monitoring get pods,svc,pvc -o wide
