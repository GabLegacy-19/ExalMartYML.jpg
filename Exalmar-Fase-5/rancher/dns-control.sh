#!/usr/bin/env bash
set -euo pipefail
ip_rancher=${1:?Uso: bash rancher/dns-control.sh IP_TAILSCALE_DE_RANCHER}
k() { sudo k3s kubectl "$@"; }
if ! k -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -q 'custom/\*.server'; then
  echo "CoreDNS de Control no importa archivos .server. Revisa k3s antes de seguir." >&2
  exit 1
fi
datos=$(python3 - "$ip_rancher" <<'PY'
import ipaddress
import json
import sys
address = ipaddress.IPv4Address(sys.argv[1])
if address not in ipaddress.ip_network("100.64.0.0/10"):
    raise SystemExit("Indica la IPv4 de Tailscale de la VM Rancher.")
server = "rancher.exalmar.test:53 {\n    hosts {\n        " + str(address) + " rancher.exalmar.test\n    }\n}\n"
print(json.dumps({"data": {"rancher-exalmar.server": server}}))
PY
)
if ! k -n kube-system get configmap coredns-custom --ignore-not-found -o name | grep -q .; then
  k -n kube-system create configmap coredns-custom
fi
k -n kube-system patch configmap coredns-custom --type=merge -p "$datos"
k -n kube-system rollout restart deployment/coredns
k -n kube-system rollout status deployment/coredns --timeout=180s
