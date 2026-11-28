#!/usr/bin/env bash
set -euo pipefail
umask 077

# The SSH forced command accepts only two release SHAs and a short-lived registry token.
export AGRIDO_ROOT=/opt/agrido-infra
export AGRIDO_BACKUP_DIR=/var/backups/agrido/staging-dumps
export AGRIDO_BACKUP_CONFIG=/etc/agrido/staging-backup.env
cd "$AGRIDO_ROOT"
[[ -f .staging-only ]] && grep -qx 'AGRIDO_PROJECT_NAME=agrido-staging' .env
IFS= read -r -t 10 web_sha
IFS= read -r -t 10 backend_sha
IFS= read -r -t 10 registry_token
[[ "$web_sha" =~ ^[a-f0-9]{40}$ && "$backend_sha" =~ ^[a-f0-9]{40}$ ]]
[[ "$registry_token" =~ ^[[:alnum:]_.-]{20,512}$ ]]

session_dir=$(mktemp -d /run/agrido-staging.XXXXXXXX)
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
node scripts/validate-release.mjs "$session_dir/candidate.env"
if [[ -f .staging-preloaded-images ]]; then
  export AGRIDO_STAGE_PRELOADED=1
else
  printf '%s' "$registry_token" | docker login ghcr.io --username ThanDongVanHoc --password-stdin >/dev/null
fi
unset registry_token
bash scripts/deploy.sh "$session_dir/candidate.env"

