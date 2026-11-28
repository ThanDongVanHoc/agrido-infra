#!/usr/bin/env bash
set -euo pipefail
umask 077
[[ $# == 3 ]] || { echo 'Usage: drill-staging-restore.sh db.dump audio.tar.gz raw.tar.gz' >&2; exit 1; }
[[ -f /opt/agrido-infra/.staging-only ]]
db=$(realpath -e "$1")
audio=$(realpath -e "$2")
raw=$(realpath -e "$3")
[[ $db == /var/backups/agrido/staging-dumps/* && $audio == /var/backups/agrido/staging-dumps/* && $raw == /var/backups/agrido/staging-dumps/* ]]
scratch=$(mktemp -d /tmp/agrido-restore.XXXXXXXX)
container="agrido-restore-drill-${scratch##*.}"
cleanup() {
  docker stop --time 5 "$container" >/dev/null 2>&1 || true
  if [[ $scratch == /tmp/agrido-restore.* ]]; then rm -rf -- "$scratch"; fi
}
trap cleanup EXIT
start=$(date +%s)
docker run -d --rm --name "$container" --network none --memory 550m --cpus 0.75 \
  -e POSTGRES_USER=agrido -e POSTGRES_DB=agrido -e POSTGRES_HOST_AUTH_METHOD=trust postgres:16 >/dev/null
for attempt in {1..30}; do
  if docker exec "$container" pg_isready -h 127.0.0.1 -U agrido -d agrido >/dev/null 2>&1; then break; fi
  sleep 1
done
docker exec -i "$container" pg_restore -U agrido -d agrido --exit-on-error --single-transaction < "$db"
mkdir "$scratch/audio" "$scratch/raw"
tar --no-same-owner -xzf "$audio" -C "$scratch/audio"
tar --no-same-owner -xzf "$raw" -C "$scratch/raw"
test -d "$scratch/audio/published"
count=$(docker exec "$container" psql -U agrido -d agrido -Atc 'SELECT count(*) FROM "_prisma_migrations" WHERE "finished_at" IS NOT NULL AND "rolled_back_at" IS NULL;')
[[ $count =~ ^[0-9]+$ && $count -gt 0 ]]
audio_rows=$(docker exec "$container" psql -U agrido -d agrido -Atc 'SELECT "objectKey", checksum FROM "AudioAsset" WHERE status = $$READY$$;')
audio_count=0
while IFS='|' read -r key check; do
  [[ -z $key ]] && continue
  ((audio_count+=1))
  [[ $key =~ ^[a-f0-9-]+\.wav$ && $check =~ ^[a-f0-9]{64}$ ]]
  printf '%s  %s\n' "$check" "$scratch/audio/published/$key" | sha256sum --quiet -c -
done <<< "$audio_rows"
raw_rows=$(docker exec "$container" psql -U agrido -d agrido -Atc 'SELECT DISTINCT "rawObjectKey" FROM "SourceRevision" WHERE "rawObjectKey" IS NOT NULL;')
raw_count=0
while IFS= read -r key; do
  [[ -z $key ]] && continue
  [[ $key =~ ^[a-f0-9-]{36}/([a-f0-9]{64})\.txt$ ]]
  printf '%s  %s\n' "${BASH_REMATCH[1]}" "$scratch/raw/$key" | sha256sum --quiet -c -
  ((raw_count+=1))
done <<< "$raw_rows"
printf 'Restore drill completed in %ss. Applied migrations: %s. Audio checksums: %s. Raw checksums: %s.\n' "$(( $(date +%s) - start ))" "$count" "$audio_count" "$raw_count"
