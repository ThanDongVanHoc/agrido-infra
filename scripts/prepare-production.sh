#!/usr/bin/env bash
set -euo pipefail
umask 077

# Start an isolated application stack on the existing VPS without binding public ports.
[[ $# == 2 ]] || { echo "Usage: prepare-production.sh domain release.env" >&2; exit 1; }
[[ ${EUID} == 0 ]] || { echo 'Run as root.' >&2; exit 1; }
domain=$1
[[ "$domain" =~ ^[a-z0-9][a-z0-9.-]*\.[a-z]{2,}$ && "$domain" != *..* ]]
release=$(realpath "$2")
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
root=/opt/agrido-production
envfile=$root/.env
data=/var/lib/agrido/production
secrets=/etc/agrido/production
node "$repo/scripts/validate-release.mjs" "$release"

install -d -m 0750 "$root"
exec 9>"$root/.deploy.lock"
flock -n 9 || { echo 'Another production deployment is running.' >&2; exit 1; }
if [[ ! -f "$envfile" ]]; then
  cat > "$envfile" <<EOF
AGRIDO_PROJECT_NAME=agrido-production
AGRIDO_DOMAIN=$domain
AGRIDO_ENVIRONMENT=production
AGRIDO_SHARED_EDGE=1
AGRIDO_PASSWORD_RECOVERY=0
AGRIDO_TEST_ADAPTERS=0
AGRIDO_SECRETS_DIR=$secrets
AGRIDO_AUDIO_DIR=$data/audio
AGRIDO_RAW_DIR=$data/raw
AGRIDO_WORKER_EGRESS_INTERNAL=false
INGEST_APPROVED_CONNECTORS=open-meteo-can-tho-v1,open-meteo-dak-lak-v1
OPEN_METEO_ACCESS_MODE=non-commercial
AGRIDO_SUMMARY_ADAPTER=extractive
AGRIDO_TTS_ADAPTER=espeak-ng
EOF
fi
grep -qx 'AGRIDO_PROJECT_NAME=agrido-production' "$envfile"
grep -qx "AGRIDO_DOMAIN=$domain" "$envfile"
grep -qx 'AGRIDO_ENVIRONMENT=production' "$envfile"
grep -qx 'AGRIDO_TEST_ADAPTERS=0' "$envfile"
if [[ -f "$root/.release.env" ]] && ! cmp -s "$release" "$root/.release.env"; then
  echo 'Existing production stack needs the regular backup and rollout workflow.' >&2
  exit 1
fi

AGRIDO_SECRETS_DIR="$secrets" AGRIDO_AUDIO_DIR="$data/audio" AGRIDO_RAW_DIR="$data/raw" bash "$repo/scripts/provision-vps.sh"
install -m 0644 "$repo/compose.yaml" "$root/compose.yaml"
files=(-f "$root/compose.yaml")
proxy_services=()
if [[ -f "$repo/compose.source-proxies.yaml" ]]; then
  install -m 0644 "$repo/compose.source-proxies.yaml" "$root/compose.source-proxies.yaml"
  files+=(-f "$root/compose.source-proxies.yaml")
  proxy_services=(source-open-meteo source-nchmf source-world-bank source-farm-news)
fi
compose() { docker compose -p agrido-production --env-file "$envfile" --env-file "$release" "${files[@]}" "$@"; }
compose config --quiet
compose up -d --wait --wait-timeout 120 postgres redis
compose run --rm -T --pull never migrator
compose up -d --pull never --wait --wait-timeout 180 api worker web "${proxy_services[@]}"
install -m 0600 "$release" "$root/.release.env"
echo 'Production containers are ready on private networks.'
