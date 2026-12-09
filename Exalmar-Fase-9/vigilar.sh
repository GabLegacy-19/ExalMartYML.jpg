#!/bin/sh
set -eu
if [ "$#" -ne 1 ]; then
  printf 'Uso: sh vigilar.sh URL\n' >&2
  exit 2
fi
printf 'hora_utc,http\n'
while true; do
  inicio=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
  codigo=$(curl --silent --connect-timeout 2 --max-time 3 --output /dev/null \
    --write-out '%{http_code}' "$1") || codigo=000
  printf '%s,%s\n' "$inicio" "$codigo"
  sleep 2
done
