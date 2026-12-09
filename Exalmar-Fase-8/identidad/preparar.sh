#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
umask 077

IP_ID=$(tailscale ip -4)
if [[ ! "$IP_ID" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
  printf 'Control necesita su IP IPv4 de Tailscale.\n' >&2
  exit 1
fi
if [[ -e .env ]]; then
  grep -Fxq "ID_IP=$IP_ID" .env || {
    printf 'La IP Tailscale cambió. Reemite el certificado para la nueva IP antes de continuar.\n' >&2
    exit 1
  }
  [[ -s .identidad-local/ca.crt && -s .identidad-local/server.p12 ]]
  printf 'Se conserva la configuración de https://%s:18443\n' "$IP_ID"
  exit 0
fi

mkdir -p .identidad-local
TMP_ID=$(mktemp -d .identidad-local/generar.XXXXXXXX)
trap 'rm -f -- "$TMP_ID"/{ca.key,ca.crt,ca.srl,server.key,server.csr,server.crt,server.ext,server.p12,.env}; rmdir -- "$TMP_ID"' EXIT

openssl req -x509 -newkey rsa:3072 -nodes -sha256 -days 90 \
  -subj '/CN=Exalmar CA de laboratorio Fase 8' \
  -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' \
  -addext 'keyUsage=critical,keyCertSign,cRLSign' \
  -keyout "$TMP_ID/ca.key" -out "$TMP_ID/ca.crt"
openssl req -new -newkey rsa:2048 -nodes -subj "/CN=$IP_ID" \
  -keyout "$TMP_ID/server.key" -out "$TMP_ID/server.csr"
printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectAltName=IP:%s\n' "$IP_ID" > "$TMP_ID/server.ext"
openssl x509 -req -sha256 -days 60 -in "$TMP_ID/server.csr" \
  -CA "$TMP_ID/ca.crt" -CAkey "$TMP_ID/ca.key" -CAcreateserial \
  -extfile "$TMP_ID/server.ext" -out "$TMP_ID/server.crt"
openssl verify -CAfile "$TMP_ID/ca.crt" -verify_ip "$IP_ID" "$TMP_ID/server.crt"

export ID_STORE_PASSWORD
ID_STORE_PASSWORD=$(openssl rand -hex 24)
openssl pkcs12 -export -in "$TMP_ID/server.crt" -inkey "$TMP_ID/server.key" \
  -certfile "$TMP_ID/ca.crt" -out "$TMP_ID/server.p12" -passout env:ID_STORE_PASSWORD
printf 'ID_IP=%s\nPG_ID_PASSWORD=%s\nKC_ADMIN_PASSWORD=%s\nTLS_STORE_PASSWORD=%s\n' \
  "$IP_ID" "$(openssl rand -hex 24)" "$(openssl rand -hex 24)" "$ID_STORE_PASSWORD" > "$TMP_ID/.env"
unset ID_STORE_PASSWORD
chmod 644 "$TMP_ID/server.p12"
mv -- "$TMP_ID/ca.crt" "$TMP_ID/ca.key" "$TMP_ID/ca.srl" "$TMP_ID/server.p12" .identidad-local/
mv -- "$TMP_ID/.env" .env
printf 'Keycloak se publicará en https://%s:18443.\n' "$IP_ID"
