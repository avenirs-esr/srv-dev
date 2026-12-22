#!/bin/bash
# Copies the data of the platform service from the back-office database, where they were before the
# service existed: configurations, files, terms of use and tools. See the README of srv-dev.
#
#   import-platform-data.sh            refuses if platform already holds tools or terms of use
#   import-platform-data.sh --replace  replaces them
#
# avenirs_back_office is only read. avenirs_platform is written in one transaction: all or nothing.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

case "${1:-}" in
  "") replace=off ;;
  --replace) replace=on ;;
  *) echo "usage: $0 [--replace]" >&2; exit 2 ;;
esac

docker compose exec -T -e REPLACE="$replace" postgresql-primary bash -s <<'CONTAINER'
set -euo pipefail
work=$(mktemp -d); trap 'rm -rf "${work:?}"' EXIT
sql() { psql -X -q -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$1"; }

# Table and columns, in the order of the foreign keys
tables=(
  "configuration id,created_at,updated_at,key,scope,value"
  "configuration_translation id,created_at,updated_at,language,value,configuration_id"
  "file id,created_at,updated_at,file_name,file_type,size,uri,uploaded_by,uploaded_at,is_restricted"
  "cgu id,created_at,updated_at,file_id,version,uploaded_at"
  "tool id,created_at,updated_at,name,description,url,banner_id,institution_id"
)

# One snapshot for the five tables
{
  echo "BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;"
  for entry in "${tables[@]}"; do
    read -r table columns <<< "$entry"
    echo "\\copy dev.$table ($columns) TO '$work/$table'"
  done
  echo "COMMIT;"
} | sql avenirs_back_office

{
  echo "BEGIN;"
  # Waits for the writes in progress, and holds back the others until the end
  echo "LOCK TABLE dev.configuration, dev.configuration_translation, dev.file, dev.cgu, dev.tool;"
  if [ "$REPLACE" = off ]; then
    cat <<'SQL'
DO $$ BEGIN
  IF EXISTS (SELECT FROM dev.tool) OR EXISTS (SELECT FROM dev.cgu) OR EXISTS (SELECT FROM dev.file) THEN
    RAISE EXCEPTION 'platform already holds tools, terms of use or files: nothing copied (--replace to overwrite them)';
  END IF;
END $$;
SQL
  fi
  # The default configurations added at the startup of platform are replaced by the real ones
  echo "TRUNCATE dev.tool, dev.cgu, dev.file, dev.configuration_translation, dev.configuration;"
  # The first terms of use may have no row in file: accepted by the back-office (NOT VALID key)
  echo "SET LOCAL session_replication_role = replica;"
  for entry in "${tables[@]}"; do
    read -r table columns <<< "$entry"
    echo "\\copy dev.$table ($columns) FROM '$work/$table'"
  done
  echo "COMMIT;"
} | sql avenirs_platform

for entry in "${tables[@]}"; do
  read -r table _ <<< "$entry"
  echo "$table: $(echo "SELECT count(*) FROM dev.$table" | psql -X -At --username "$POSTGRES_USER" --dbname avenirs_platform) row(s)"
done
CONTAINER
