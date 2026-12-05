#!/bin/sh
# Dumps every database to backups/<date>.sql.gz and keeps the last 14. Run nightly from cron
# (README.md). Copy the folder off the server too: a backup on the same disk does not
# survive losing the server.
set -eu
cd "$(dirname "$0")/.."
mkdir -p backups
file="backups/$(date +%F).sql.gz"
docker compose exec -T db pg_dumpall -U postgres | gzip > "$file.tmp"
mv "$file.tmp" "$file"
ls -1t backups/*.sql.gz | tail -n +15 | xargs -r rm --
echo "backup: $file"
