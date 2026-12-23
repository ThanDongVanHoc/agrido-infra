#!/usr/bin/env bash
# Restores a backup into a scratch database, applies the candidate migrations and compares row counts.
# The live database is only read.
set -euo pipefail
[[ $# == 1 && -f $1/db.dump ]] || { echo 'Usage: rehearse-restore.sh /path/to/backup' >&2; exit 1; }
dump=$(realpath "$1/db.dump")
cd "${AGRIDO_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
scratch=agrido_rehearsal
sql(){ docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U agrido -d "$1" -At -c "$2" < /dev/null; }
counts(){
  sql "$1" 'SELECT json_build_object(
    $$users$$,(SELECT count(*) FROM "User"),$$articles$$,(SELECT count(*) FROM "Article"),
    $$revisions$$,(SELECT count(*) FROM "ArticleRevision"),
    $$publications$$,(SELECT count(*) FROM "ArticlePublication"),
    $$sources$$,(SELECT count(*) FROM "SourceRecord"),$$briefings$$,(SELECT count(*) FROM "Briefing"),
    $$audio$$,(SELECT count(*) FROM "AudioAsset"),$$audit$$,(SELECT count(*) FROM "AuditEvent"))'
}
cleanup(){ sql postgres "DROP DATABASE IF EXISTS $scratch WITH (FORCE)" > /dev/null; }
cleanup
trap cleanup EXIT
sql postgres "CREATE DATABASE $scratch" > /dev/null
docker compose exec -T postgres pg_restore -U agrido -d "$scratch" --exit-on-error --no-owner < "$dump"
before=$(counts "$scratch")
docker compose run --rm -T -e DB_NAME="$scratch" migrator < /dev/null
after=$(counts "$scratch")
echo "restored: $before"
echo "migrated: $after"
[[ $before == "$after" ]] || { echo 'Migrations changed the number of existing rows' >&2; exit 1; }
