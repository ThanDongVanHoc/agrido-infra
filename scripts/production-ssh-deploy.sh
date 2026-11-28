#!/usr/bin/env bash
set -euo pipefail
umask 077

export AGRIDO_ROOT=/opt/agrido-production
export AGRIDO_SHARED_EDGE=1
export AGRIDO_VERIFY_PUBLIC=1
export AGRIDO_BACKUP_DIR=/var/backups/agrido/production-dumps
export AGRIDO_BACKUP_CONFIG=/etc/agrido/production-backup.env
export AGRIDO_OBS_DIR=/etc/agrido/production-observability

cd "$AGRIDO_ROOT"
grep -qx 'AGRIDO_ENVIRONMENT=production' .env
grep -qx 'AGRIDO_PROJECT_NAME=agrido-production' .env
[[ -s "$AGRIDO_BACKUP_CONFIG" ]] || { echo 'Production backup is not configured.' >&2; exit 1; }
[[ -f .public-release ]] || { echo 'Production traffic has not been enabled.' >&2; exit 1; }

IFS= read -r -t 10 web_sha
IFS= read -r -t 10 backend_sha
IFS= read -r -t 10 registry_token
[[ "$web_sha" =~ ^[a-f0-9]{40}$ && "$backend_sha" =~ ^[a-f0-9]{40}$ ]]
[[ "$registry_token" =~ ^[[:alnum:]_.-]{20,512}$ ]]

session_dir=$(mktemp -d /run/agrido-production-release.XXXXXXXX)
export DOCKER_CONFIG="$session_dir/docker"
mkdir "$DOCKER_CONFIG"
cleanup() {
  docker logout ghcr.io >/dev/null 2>&1 || true
  rm -f -- "$session_dir/candidate.env" "$DOCKER_CONFIG/config.json"
  rmdir -- "$DOCKER_CONFIG" "$session_dir"
}
trap cleanup EXIT
printf 'WEB_IMAGE=ghcr.io/thandongvanhoc/agrido-web:sha-%s\nAPI_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-api:sha-%s\nWORKER_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-worker:sha-%s\nMIGRATOR_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-migrator:sha-%s\n' \
  "$web_sha" "$backend_sha" "$backend_sha" "$backend_sha" > "$session_dir/candidate.env"
printf '%s' "$registry_token" | docker login ghcr.io --username ThanDongVanHoc --password-stdin >/dev/null
unset registry_token
bash scripts/deploy.sh "$session_dir/candidate.env"
