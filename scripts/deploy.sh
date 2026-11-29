#!/usr/bin/env bash
set -euo pipefail
root_dir=${AGRIDO_ROOT:-/opt/agrido-infra}
env_file=${AGRIDO_ENV_FILE:-$root_dir/.env}
[[ $# == 1 ]] || { echo 'Usage: deploy.sh /absolute/path/to/release.env' >&2; exit 1; }
release=$(realpath "$1")
cd "$root_dir"
node scripts/validate-release.mjs "$release"
exec 9> .deploy.lock
flock -n 9 || { echo 'Another deployment is running' >&2; exit 1; }
files=(-f compose.yaml)
if [[ -f compose.shared-edge.yaml ]]; then
  grep -qx 'AGRIDO_PROJECT_NAME=agrido-staging' "$env_file"
  files+=(-f compose.shared-edge.yaml)
fi
proxy_services=()
if [[ -f compose.source-proxies.yaml ]]; then
  files+=(-f compose.source-proxies.yaml)
  proxy_services=(source-open-meteo source-nchmf source-world-bank source-farm-news)
fi
compose(){ docker compose --env-file "$env_file" --env-file "$release" "${files[@]}" "$@"; }
previous=$root_dir/.release.env
services=(web api worker caddy)
shared_edge=${AGRIDO_SHARED_EDGE:-0}
if [[ $shared_edge == 1 ]]; then
  grep -qx 'AGRIDO_ENVIRONMENT=production' "$env_file"
  grep -qx 'AGRIDO_PROJECT_NAME=agrido-production' "$env_file"
  services=(web api worker)
fi
services+=("${proxy_services[@]}")
restore_services=("${services[@]}")
new_proxy=false
if (( ${#proxy_services[@]} )) && [[ -z "$(compose ps --status running -q source-farm-news)" ]]; then
  restore_services=("${services[@]:0:${#services[@]}-1}")
  new_proxy=true
fi
changed=false
rollback(){
 status=$?;trap - EXIT
 if (( status != 0 )) && [[ $changed == true ]]; then
  if [[ -f $previous ]]; then
   echo 'Restoring previous application images; database migrations are not reversed.' >&2
   if [[ $new_proxy == true ]]; then compose stop source-farm-news || true; fi
   docker compose --env-file "$env_file" --env-file "$previous" "${files[@]}" up -d --wait --wait-timeout 180 "${restore_services[@]}" || true
  else
   echo 'Stopping application services after a failed first deployment.' >&2
   compose stop "${services[@]}" || true
  fi
 fi
 exit "$status"
}
trap rollback EXIT
compose config --quiet
if [[ ${AGRIDO_STAGE_PRELOADED:-0} == 1 ]]; then
 [[ -f .staging-only ]] && grep -qx 'AGRIDO_PROJECT_NAME=agrido-staging' "$env_file"
 while IFS='=' read -r name image; do
  [[ -n "$name" && "$name" != \#* ]] || continue
  expected_sha=${image##*:sha-}
  actual_sha=$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$image")
  [[ "$actual_sha" == "$expected_sha" ]] || { echo "Preloaded image revision differs for $name" >&2; exit 1; }
 done < "$release"
else
 compose pull web api worker migrator
fi
compose up -d --wait --wait-timeout 120 postgres redis
# Back up against the active release, or candidate pins for an initial empty DB.
backup_release=$release
[[ ! -f $previous ]] || backup_release=$previous
AGRIDO_RELEASE_FILE="$backup_release" bash scripts/backup.sh
compose run --rm -T migrator
changed=true
compose up -d --wait --wait-timeout 180 "${services[@]}"
if [[ $shared_edge != 1 || ${AGRIDO_VERIFY_PUBLIC:-0} == 1 ]]; then
  domain=$(sed -n 's/^AGRIDO_DOMAIN=//p' "$env_file" | tail -1)
  for endpoint in /api/v1/health/ready /health; do
    curl --fail --silent --show-error --max-time 15 --retry 15 --retry-all-errors --retry-delay 5 --retry-max-time 90 "https://$domain$endpoint" >/dev/null
  done
fi
if [[ $release != "$previous" ]]; then
 [[ ! -f $previous ]] || cp "$previous" .release.previous.env
 cp "$release" .release.pending.env
 chmod 0600 .release.pending.env
 mv .release.pending.env "$previous"
fi
trap - EXIT
echo 'Release deployed and readiness verified.'
