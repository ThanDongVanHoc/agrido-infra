#!/usr/bin/env bash
# Replaces the Groq key used by the API and the worker. Reads the key on stdin, never prints it.
# Nothing changes unless Groq accepts the key. If the services fail to start, the old key returns.
set -euo pipefail
umask 077
(( EUID == 0 )) || { echo 'Run with sudo' >&2; exit 1; }
cd "${AGRIDO_ROOT:-/opt/agrido-demo/agrido-infra}"
key=$(head -c 400 | tr -d '[:space:]\357\273\277')
[[ $key =~ ^gsk_[A-Za-z0-9]{20,200}$ ]] || { echo 'This is not a Groq key (gsk_...). Nothing changed.' >&2; exit 1; }
target=$(sed -n 's/^AGRIDO_SECRETS_DIR=//p' .env | tail -n 1)/providers/groq_api_key
[[ -f $target ]] || { echo "Cannot find the current key file" >&2; exit 1; }
[[ $(<"$target") != "$key" ]] || { echo 'This key is already in use. Nothing changed.'; exit 0; }
exec 9> .deploy.lock
flock -n 9 || { echo 'A deployment is running. Try again in a few minutes.' >&2; exit 1; }
code=$(printf 'header = "Authorization: Bearer %s"\n' "$key" |
  curl --config - --silent --output /dev/null --write-out '%{http_code}' --max-time 30 \
    https://api.groq.com/openai/v1/models) || code=000
[[ $code == 200 ]] || { echo "Groq did not accept the key (HTTP $code). Nothing changed." >&2; exit 1; }
echo 'Groq accepted the key.'
# The same files as the running site. Leaving one out would switch that part off.
files=()
for file in compose.yaml compose.source-proxies.yaml compose.single-vm.yaml compose.ai.yaml \
  compose.local-voice.yaml compose.push.yaml azure-demo.compose.yaml; do
  [[ -f $file ]] && files+=(-f "$file")
done
dc(){ docker compose -p "${AGRIDO_PROJECT:-agrido-azure-demo}" "${files[@]}" "$@"; }
dc config --quiet
old=$(mktemp "$target.old.XXXXXX"); new=$(mktemp "$target.new.XXXXXX")
trap 'rm -f "$old" "$new"' EXIT
cp -p "$target" "$old"
printf '%s' "$key" > "$new"; chown --reference="$target" "$new"; chmod 0400 "$new"
restart(){ dc up -d --no-deps --force-recreate --wait --wait-timeout 150 api worker > /dev/null 2>&1; }
# Mounted files keep pointing at the old copy, so both services must be recreated.
mv "$new" "$target"
if restart && curl -fsS --retry 10 --retry-delay 2 --retry-all-errors --max-time 15 -o /dev/null \
  "https://$(sed -n 's/^AGRIDO_DOMAIN=//p' .env | tail -n 1)/api/v1/health/ready"; then
  echo 'Done. AgriDo is using the new Groq key.'
else
  echo 'The services did not start. Restoring the old key.' >&2
  mv "$old" "$target"; restart || true
  exit 1
fi
