#!/usr/bin/env bash
set -euo pipefail
umask 077

root_dir=${AGRIDO_ROOT:-/opt/agrido-infra}
env_file=${AGRIDO_ENV_FILE:-$root_dir/.env}
release_file=${AGRIDO_RELEASE_FILE:-$root_dir/.release.env}
backup_dir=${AGRIDO_BACKUP_DIR:-/var/backups/agrido}
audio_dir=${AGRIDO_AUDIO_DIR:-$(sed -n 's/^AGRIDO_AUDIO_DIR=//p' "$env_file" | tail -n 1)}
raw_dir=${AGRIDO_RAW_DIR:-$(sed -n 's/^AGRIDO_RAW_DIR=//p' "$env_file" | tail -n 1)}
backup_config=${AGRIDO_BACKUP_CONFIG:-/etc/agrido/backup.env}
if [[ -f $backup_config ]]; then
  # Operator-owned file containing restic repository and credential-file paths.
  set -a
  source "$backup_config"
  set +a
fi
if [[ -z $audio_dir || -z $raw_dir || ! -d $audio_dir/published || ! -d $raw_dir ]]; then
  echo "Existing AGRIDO_AUDIO_DIR/published and AGRIDO_RAW_DIR are required" >&2
  exit 1
fi
if [[ -z ${RESTIC_REPOSITORY:-} || -z ${RESTIC_PASSWORD_FILE:-} ]]; then
  echo "RESTIC_REPOSITORY and RESTIC_PASSWORD_FILE are required for off-host backup" >&2
  exit 1
fi
cd "$root_dir"
exec 8> "$root_dir/.backup.lock"
flock -n 8 || { echo "Another backup is in progress" >&2; exit 1; }
mkdir -p "$backup_dir"
stamp=$(date -u +%Y%m%dT%H%M%SZ)
db_tmp="$backup_dir/db-$stamp.dump.tmp"
audio_tmp="$backup_dir/audio-$stamp.tar.gz.tmp"
raw_tmp="$backup_dir/raw-$stamp.tar.gz.tmp"
trap 'rm -f "$db_tmp" "$audio_tmp" "$raw_tmp"' EXIT

docker compose --env-file "$env_file" --env-file "$release_file" -f compose.yaml exec -T postgres \
  pg_dump -U agrido -d agrido -Fc > "$db_tmp"
docker compose --env-file "$env_file" --env-file "$release_file" -f compose.yaml exec -T postgres \
  pg_restore --list < "$db_tmp" > /dev/null
tar -C "$audio_dir" -czf "$audio_tmp" published
tar --exclude='./test-mail' -C "$raw_dir" -czf "$raw_tmp" .
mv "$db_tmp" "$backup_dir/db-$stamp.dump"
mv "$audio_tmp" "$backup_dir/audio-$stamp.tar.gz"
if [[ -f $raw_tmp ]]; then
  mv "$raw_tmp" "$backup_dir/raw-$stamp.tar.gz"
fi

backup_files=("$backup_dir/db-$stamp.dump" "$backup_dir/audio-$stamp.tar.gz")
if [[ -f $backup_dir/raw-$stamp.tar.gz ]]; then
  backup_files+=("$backup_dir/raw-$stamp.tar.gz")
fi
restic backup "${backup_files[@]}"
metrics=${AGRIDO_OBS_DIR:-/etc/agrido/observability}/metrics
if [[ -d $metrics ]]; then
  temp_metric=$(mktemp "$metrics/.backup.XXXXXX")
  printf 'agrido_backup_last_success_timestamp_seconds %s\n' "$(date +%s)" > "$temp_metric"
  chmod 0644 "$temp_metric"
  mv "$temp_metric" "$metrics/agrido-backup.prom"
fi
echo "Backup complete: $stamp"
