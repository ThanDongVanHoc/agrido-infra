#!/usr/bin/env bash
set -euo pipefail

if [[ ${AGRIDO_PROJECT_NAME:-} != agrido-staging ]]; then
  echo "Set AGRIDO_PROJECT_NAME=agrido-staging to protect production" >&2
  exit 1
fi
if (( $# < 2 || $# > 3 )); then
  echo "Usage: $0 db.dump audio.tar.gz [raw.tar.gz]" >&2
  exit 1
fi
db_dump=$1
audio_archive=$2
raw_archive=${3:-}
db_dump=$(realpath -e "$db_dump")
audio_archive=$(realpath -e "$audio_archive")
if [[ -n $raw_archive ]]; then raw_archive=$(realpath -e "$raw_archive"); fi
root_dir=${AGRIDO_ROOT:-/opt/agrido-staging}
env_file=${AGRIDO_ENV_FILE:-$root_dir/.env}
if [[ $root_dir == /opt/agrido || $root_dir == /opt/agrido-infra || ! -f $root_dir/.staging-only ]]; then
  echo "Staging root and .staging-only marker are required" >&2
  exit 1
fi
if ! grep -qx 'AGRIDO_PROJECT_NAME=agrido-staging' "$env_file"; then
  echo "Staging Compose project is required in $env_file" >&2
  exit 1
fi
audio_dir=${AGRIDO_AUDIO_DIR:-$(sed -n 's/^AGRIDO_AUDIO_DIR=//p' "$env_file" | tail -n 1)}
raw_dir=${AGRIDO_RAW_DIR:-$(sed -n 's/^AGRIDO_RAW_DIR=//p' "$env_file" | tail -n 1)}
if [[ -z $audio_dir || ! -d $audio_dir/published || ! -d $audio_dir/quarantine ]]; then
  echo "Existing staging audio directories are required" >&2
  exit 1
fi
if [[ -n $raw_archive && ( -z $raw_dir || ! -d $raw_dir ) ]]; then
  echo "Existing staging raw directory is required for raw restore" >&2
  exit 1
fi
# Extract before stopping services; retain replaced data for inspection.
tar -tzf "$audio_archive" | awk '$0 !~ /^published(\/|$)/ || $0 ~ /(^|\/)\.\.(\/|$)/ {exit 1}'
audio_stage=$(mktemp -d "$audio_dir/.restore.XXXXXX")
tar --no-same-owner -C "$audio_stage" -xzf "$audio_archive"
test -d "$audio_stage/published"
if [[ -n $raw_archive ]]; then
  raw_stage=$(mktemp -d "${raw_dir}.restore.XXXXXX")
  tar --no-same-owner -C "$raw_stage" -xzf "$raw_archive"
fi
cd "$root_dir"
exec 9> .deploy.lock
flock -n 9 || { echo "Deployment or restore is in progress" >&2; exit 1; }
exec 8> .backup.lock
flock -n 8 || { echo "Backup is in progress" >&2; exit 1; }

docker compose --env-file "$env_file" --env-file "$root_dir/.release.env" -f compose.yaml stop caddy web api worker
docker compose --env-file "$env_file" --env-file "$root_dir/.release.env" -f compose.yaml exec -T postgres \
  pg_restore -U agrido -d agrido --clean --if-exists --exit-on-error --single-transaction < "$db_dump"
stamp=$(date -u +%Y%m%dT%H%M%SZ)
mv "$audio_dir/published" "$audio_dir/quarantine/pre-restore-$stamp"
mv "$audio_stage/published" "$audio_dir/published"
rmdir "$audio_stage"
if [[ -n $raw_archive ]]; then
  chmod --reference="$raw_dir" "$raw_stage"
  mv "$raw_dir" "${raw_dir}.pre-restore-$stamp"
  mv "$raw_stage" "$raw_dir"
fi
docker compose --env-file "$env_file" --env-file "$root_dir/.release.env" -f compose.yaml up -d --force-recreate --wait --wait-timeout 120 web api worker caddy
echo "Restore completed. Verify publication/audio consistency before accepting traffic."
