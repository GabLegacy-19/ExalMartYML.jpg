#!/usr/bin/env bash
set -euo pipefail
: "${RANCHER_VERSION:?Indica la versión del chart Rancher compatible}"
: "${CERT_MANAGER_VERSION:?Indica la versión compatible de cert-manager}"
repo_url="${RANCHER_REPO_URL:-https://releases.rancher.com/server-charts/stable}"
command -v helm >/dev/null
test -f /etc/rancher/k3s/k3s.yaml
[[ "$(hostname -s)" == exalmar-rancher ]]

# Esta operación apunta al k3s de gestión de la VM Rancher.
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
if [[ -n "${RANCHER_CHART_PATH:-}" ]]; then
  test -f "$RANCHER_CHART_PATH"
  chart="$RANCHER_CHART_PATH"
  chart_args=()
  metadata=$(helm show chart "$chart")
  grep -Fx "version: $RANCHER_VERSION" <<< "$metadata"
else
  helm repo add rancher-exalmar "$repo_url" --force-update
  helm repo update rancher-exalmar
  chart=rancher-exalmar/rancher
  chart_args=(--version "$RANCHER_VERSION")
  helm show chart "$chart" "${chart_args[@]}"
fi
helm upgrade --install cert-manager oci://quay.io/jetstack/charts/cert-manager \
  --version "$CERT_MANAGER_VERSION" --namespace cert-manager --create-namespace \
  --set crds.enabled=true --wait --timeout 8m
helm upgrade --install rancher "$chart" "${chart_args[@]}" \
  --namespace cattle-system --create-namespace \
  --set hostname=rancher.exalmar.test --set replicas=1 \
  --set ingress.ingressClassName=traefik --set ingress.tls.source=rancher \
  --set agentTLSMode=strict --wait --timeout 12m
