#!/usr/bin/env bash
# Moves a single-VM installation to images already present on the machine.
# Usage: deploy-single-vm.sh release.env   (WEB_IMAGE, API_IMAGE, WORKER_IMAGE, MIGRATOR_IMAGE, ...)
set -euo pipefail
[[ $# == 1 && -f $1 ]] || { echo 'Usage: deploy-single-vm.sh release.env' >&2; exit 1; }
release=$(realpath "$1")
cd "${AGRIDO_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
scripts=$(pwd)/scripts
exec 9> .deploy.lock
flock -n 9 || { echo 'Another deployment is running' >&2; exit 1; }
if grep -vE '^(#.*|[A-Z][A-Z0-9_]*=[^[:space:]]*)?$' "$release"; then
  echo 'Release settings must be plain NAME=value lines' >&2
  exit 1
fi
backup=$(bash "$scripts/backup-local.sh" | tail -n 1)
echo "backup: $backup"

candidate=$(mktemp .env.candidate.XXXXXX)
previous=$(mktemp .env.previous.XXXXXX)
cp .env "$previous"
names=$(sed -n 's/^\([A-Z][A-Z0-9_]*\)=.*/\1/p' "$release" | paste -sd '|')
grep -vE "^($names)=" .env > "$candidate" || true
grep -E '^[A-Z]' "$release" >> "$candidate"
# A release file written before enable-ai.sh ran must not turn the AI features off.
if grep -q '^COMPOSE_FILE=.*compose\.ai\.yaml' .env; then
  sed -i '/compose\.ai\.yaml/!s/^COMPOSE_FILE=.*/&:compose.ai.yaml/' "$candidate"
fi
chmod 0600 "$candidate" "$previous"
finish(){
  status=$?
  trap - EXIT
  rm -f "$candidate"
  if (( status != 0 )) && ! cmp -s .env "$previous"; then
    echo 'Deployment failed. Returning to the previous images; migrations are kept.' >&2
    cp "$previous" .env
    docker compose up -d --wait --wait-timeout 180 --remove-orphans >&2 || true
  fi
  rm -f "$previous"
  exit "$status"
}
trap finish EXIT
docker compose --env-file "$candidate" config --quiet
docker compose --env-file "$candidate" config --images | sort -u | while read -r image; do
  docker image inspect "$image" > /dev/null 2>&1 || docker pull -q "$image"
done
cp "$candidate" .env
docker compose up -d --wait --wait-timeout 120 postgres redis
bash "$scripts/rehearse-restore.sh" "$backup"
docker compose run --rm -T migrator < /dev/null
docker compose up -d --wait --wait-timeout 180 --remove-orphans
# Compose does not notice edits inside the mounted Caddyfile.
docker compose exec -T caddy caddy validate --config /etc/caddy/Caddyfile < /dev/null > /dev/null 2>&1
docker compose restart caddy
domain=$(sed -n 's/^AGRIDO_DOMAIN=//p' .env | tail -n 1)
for path in /health /api/v1/health/ready / /api/v1/articles; do
  curl --fail --silent --show-error --max-time 15 --retry 10 --retry-all-errors --retry-delay 3 \
    --retry-max-time 60 -o /dev/null "https://$domain$path"
done
# Last, so a rollback never leaves vector tables behind on an image without pgvector.
docker compose run --rm -T migrator ./node_modules/.bin/prisma db execute \
  --config database/prisma.config.ts --file database/semantic.sql < /dev/null
echo 'Deployed and checked over HTTPS.'
