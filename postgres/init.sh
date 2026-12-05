#!/bin/sh
# Runs once, when the database volume is empty: one role and one database per project, so
# no project can read another's data.
set -eu

for app in pulso abacus trama; do
	var="$(echo "$app" | tr '[:lower:]' '[:upper:]')_DB_PASSWORD"
	password="$(printenv "$var")"
	psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -v app="$app" -v password="$password" <<'SQL'
CREATE ROLE :"app" LOGIN PASSWORD :'password';
CREATE DATABASE :"app" OWNER :"app";
REVOKE ALL ON DATABASE :"app" FROM PUBLIC;
SQL
done
