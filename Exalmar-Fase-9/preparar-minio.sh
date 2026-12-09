#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
umask 077

if [[ $# -ne 1 || ! -x "$1" ]]; then
  printf 'Uso: bash preparar-minio.sh /ruta/al/binario/mc\n' >&2
  exit 2
fi
MC=$(realpath -- "$1")
IP=$(tailscale ip -4)
[[ "$IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2

mkdir -p .local/certs .local/mc/certs/CAs
chmod 700 .local

if [[ ! -s .local/minio.env ]]; then
  {
    printf 'IP_RESPALDOS=%s\n' "$IP"
    printf 'MINIO_ROOT_USER=admin-fase9\n'
    printf 'MINIO_ROOT_PASSWORD=%s\n' "$(openssl rand -hex 24)"
    printf 'VELERO_ACCESS_KEY=velero-exalmar\n'
    printf 'VELERO_SECRET_KEY=%s\n' "$(openssl rand -hex 24)"
  } > .local/minio.env.tmp
  mv .local/minio.env.tmp .local/minio.env
fi
source .local/minio.env
if [[ "$IP" != "$IP_RESPALDOS" ]]; then
  printf 'La IP de Control cambió. Revisa la dirección y los certificados antes de iniciar.\n' >&2
  exit 1
fi

if [[ ! -s .local/ca.crt && ! -e .local/ca.key ]]; then
  openssl req -x509 -newkey rsa:3072 -nodes -days 730 \
    -subj '/CN=Exalmar Fase 9 CA' -addext 'basicConstraints=critical,CA:TRUE' \
    -addext 'keyUsage=critical,keyCertSign,cRLSign' \
    -keyout .local/ca.key -out .local/ca.crt >/dev/null 2>&1
fi
if [[ ! -s .local/certs/public.crt ]]; then
  openssl req -newkey rsa:2048 -nodes -subj "/CN=$IP" \
    -keyout .local/certs/private.key -out .local/server.csr >/dev/null 2>&1
  printf 'subjectAltName=IP:%s\nextendedKeyUsage=serverAuth\n' "$IP" > .local/server.ext
  openssl x509 -req -in .local/server.csr -CA .local/ca.crt -CAkey .local/ca.key \
    -CAcreateserial -days 365 -sha256 -extfile .local/server.ext -out .local/certs/public.crt
fi
openssl verify -CAfile .local/ca.crt -verify_ip "$IP" .local/certs/public.crt
cp .local/ca.crt .local/mc/certs/CAs/exalmar-fase9.crt

dc() { sudo docker compose --env-file .local/minio.env "$@"; }
mc() { "$MC" --config-dir "$PWD/.local/mc" "$@"; }

if ! sudo docker image inspect exalmar-minio:2025-10-15 >/dev/null 2>&1; then
  dc build minio
fi
dc up -d --no-build --pull never

URL="https://$IP:19100"
curl -fsS --retry 12 --retry-all-errors --retry-delay 3 --max-time 5 \
  --cacert .local/ca.crt "$URL/minio/health/ready"
mc alias set fase9-admin "$URL" "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" >/dev/null
mc mb --ignore-existing fase9-admin/exalmar-velero
mc admin policy create fase9-admin exalmar-velero minio-politica.json
if ! mc admin user info fase9-admin "$VELERO_ACCESS_KEY" >/dev/null 2>&1; then
  mc admin user add fase9-admin "$VELERO_ACCESS_KEY" "$VELERO_SECRET_KEY"
fi
if ! ATTACH=$(mc admin policy attach fase9-admin exalmar-velero --user "$VELERO_ACCESS_KEY" 2>&1); then
  if [[ "$ATTACH" != *"already in effect"* && "$ATTACH" != *"has no net effect"* ]]; then
    printf '%s\n' "$ATTACH" >&2
    exit 1
  fi
fi
mc alias set fase9 "$URL" "$VELERO_ACCESS_KEY" "$VELERO_SECRET_KEY" >/dev/null
mc ls fase9/exalmar-velero >/dev/null
{
  printf '[default]\n'
  printf 'aws_access_key_id=%s\n' "$VELERO_ACCESS_KEY"
  printf 'aws_secret_access_key=%s\n' "$VELERO_SECRET_KEY"
} > .local/velero-credenciales
printf 'MinIO disponible en %s y bucket exalmar-velero creado.\n' "$URL"
