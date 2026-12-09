#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
umask 077
ID_IP=$(tailscale ip -4)
ISSUER="https://${ID_IP}:18443/realms/exalmar-lab"
CA=.identidad-local/ca.crt
curl -fsS --cacert "$CA" --max-time 10 "$ISSUER/.well-known/openid-configuration" >/dev/null
read -rsp 'Client secret de grafana-fase8 en Keycloak: ' CLIENT_SECRET
printf '\n'
if [[ -z "$CLIENT_SECRET" ]]; then
  printf 'Se requiere el secret del cliente OIDC.\n' >&2
  exit 1
fi
TMP_OIDC=$(mktemp)
trap 'rm -f -- "$TMP_OIDC"' EXIT
{
  printf 'GF_AUTH_GENERIC_OAUTH_CLIENT_ID=grafana-fase8\n'
  printf 'GF_AUTH_GENERIC_OAUTH_CLIENT_SECRET=%s\n' "$CLIENT_SECRET"
  printf 'GF_AUTH_GENERIC_OAUTH_AUTH_URL=%s/protocol/openid-connect/auth\n' "$ISSUER"
  printf 'GF_AUTH_GENERIC_OAUTH_TOKEN_URL=%s/protocol/openid-connect/token\n' "$ISSUER"
  printf 'GF_AUTH_GENERIC_OAUTH_API_URL=%s/protocol/openid-connect/userinfo\n' "$ISSUER"
  printf 'GF_AUTH_GENERIC_OAUTH_JWK_SET_URL=%s/protocol/openid-connect/certs\n' "$ISSUER"
} > "$TMP_OIDC"
unset CLIENT_SECRET
k() { sudo k3s kubectl "$@"; }
k -n monitoring create secret generic fase8-grafana-ca --from-file="ca.crt=$CA" \
  --dry-run=client -o yaml | k apply --server-side --field-manager=fase8-identidad -f -
k -n monitoring create secret generic fase8-grafana-oidc --from-env-file="$TMP_OIDC" \
  --dry-run=client -o yaml | k apply --server-side --field-manager=fase8-identidad -f -
