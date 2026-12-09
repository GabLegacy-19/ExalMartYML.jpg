#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
umask 077
if [[ ! -e .env ]]; then
  (set -o noclobber; printf 'RABBIT_PASSWORD=%s\n' "$(openssl rand -hex 24)" > .env)
fi
printf 'Entorno listo. Ejecuta sudo docker compose up -d --build.\n'
