#!/bin/sh
set -eu
umask 077
: "${PGUSER:?Falta el usuario de PostgreSQL}"
: "${PGPASSWORD:?Falta la contraseña de PostgreSQL}"
: "${PGDATABASE:?Falta el nombre de la base}"

date -u '+%Y-%m-%dT%H:%M:%SZ' > /sql/inicio-utc.txt
pg_dump --format=custom --no-owner --no-privileges --file=/sql/odoo.dump.tmp
pg_restore --list /sql/odoo.dump.tmp >/dev/null
mv /sql/odoo.dump.tmp /sql/odoo.dump
cd /sql
sha256sum odoo.dump > SHA256SUMS
printf 'Copia lógica creada y verificada en formato PostgreSQL.\n'
