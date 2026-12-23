#!/usr/bin/env bash
# Keeps recent copies of the database and media on this machine. Use backup.sh for off-host copies.
set -euo pipefail
umask 077
root_dir=${AGRIDO_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}
backup_dir=${AGRIDO_BACKUP_DIR:-/var/backups/agrido/local}
keep=${AGRIDO_BACKUP_KEEP:-7}
[[ $keep =~ ^[1-9][0-9]*$ ]] || { echo 'AGRIDO_BACKUP_KEEP must be a positive number' >&2; exit 1; }
cd "$root_dir"
setting(){ sed -n "s/^$1=//p" .env | tail -n 1; }
audio_dir=$(setting AGRIDO_AUDIO_DIR)
[[ -d $audio_dir/published ]] || { echo 'AGRIDO_AUDIO_DIR/published is required' >&2; exit 1; }
exec 8> .backup.lock
flock -n 8 || { echo 'Another backup is in progress' >&2; exit 1; }
mkdir -p "$backup_dir"
stamp=$(date -u +%Y%m%dT%H%M%SZ)
part="$backup_dir/.part-$stamp"
mkdir "$part"
trap 'rm -rf "$part"' EXIT
docker compose exec -T postgres pg_dump -U agrido -d agrido -Fc < /dev/null > "$part/db.dump"
docker compose exec -T postgres pg_restore --list < "$part/db.dump" > /dev/null
tar -C "$audio_dir" -czf "$part/audio.tar.gz" published
cp .env "$part/settings.env"
mv "$part" "$backup_dir/$stamp"
trap - EXIT
# Only directories named by this script are ever removed.
find "$backup_dir" -mindepth 1 -maxdepth 1 -type d -regextype posix-extended \
  -regex '.*/[0-9]{8}T[0-9]{6}Z' | sort | head -n "-$keep" | xargs -r rm -rf --
echo "$backup_dir/$stamp"
