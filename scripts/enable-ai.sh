#!/usr/bin/env bash
# Turns on AI drafting, multi-source synthesis, the chatbot and semantic search.
# Reads NAME=value lines on stdin so keys never appear in arguments, history or logs:
#   GROQ_API_KEY, OPENROUTER_API_KEY, CLOUDFLARE_API_TOKEN, CLOUDFLARE_ACCOUNT_ID,
#   optionally EDITOR_GROQ_API_KEY, so articles and the chatbot do not share one free quota,
#   and optionally VIENEU_TOKEN with VIENEU_URL for natural Vietnamese voices.
set -euo pipefail
umask 077
(( EUID == 0 )) || { echo 'Run as root on the VPS' >&2; exit 1; }
cd "${AGRIDO_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
exec 9> .deploy.lock
flock -n 9 || { echo 'A deployment is running' >&2; exit 1; }
declare -A given
while IFS= read -r line || [[ -n $line ]]; do
  line=${line%$'\r'}
  [[ $line =~ ^(GROQ_API_KEY|EDITOR_GROQ_API_KEY|OPENROUTER_API_KEY|CLOUDFLARE_API_TOKEN|CLOUDFLARE_ACCOUNT_ID|VIENEU_TOKEN|VIENEU_URL)=(.*)$ ]] || continue
  given[${BASH_REMATCH[1]}]=${BASH_REMATCH[2]}
done
for name in GROQ_API_KEY OPENROUTER_API_KEY CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID; do
  [[ -n ${given[$name]:-} ]] || { echo "Missing $name" >&2; exit 1; }
done
for name in "${!given[@]}"; do
  [[ ${given[$name]} =~ ^[A-Za-z0-9._:/@-]+$ ]] || { echo "$name has unexpected characters" >&2; exit 1; }
done
[[ ${given[CLOUDFLARE_ACCOUNT_ID]} =~ ^[a-fA-F0-9]{32}$ ]] || { echo 'CLOUDFLARE_ACCOUNT_ID is not valid' >&2; exit 1; }

# Ask each provider whether it accepts the key. The key travels in curl's stdin, not its arguments.
accepts(){
  local label=$1 key=$2 url=$3 code
  shift 3
  code=$(printf 'header = "Authorization: Bearer %s"\n' "$key" |
    curl --config - --silent --output /dev/null --write-out '%{http_code}' --max-time 30 "$@" "$url") || code=000
  [[ $code == 200 ]] || { echo "$label did not accept the key (HTTP $code)" >&2; return 1; }
  echo "$label: ok"
}
accepts Groq "${given[GROQ_API_KEY]}" https://api.groq.com/openai/v1/models
if [[ -n ${given[EDITOR_GROQ_API_KEY]:-} ]]; then
  accepts 'Groq (editor)' "${given[EDITOR_GROQ_API_KEY]}" https://api.groq.com/openai/v1/models
fi
accepts OpenRouter "${given[OPENROUTER_API_KEY]}" https://openrouter.ai/api/v1/key ||
  echo 'Continuing without a working fallback provider.' >&2
semantic=1
accepts Cloudflare "${given[CLOUDFLARE_API_TOKEN]}" \
  "https://api.cloudflare.com/client/v4/accounts/${given[CLOUDFLARE_ACCOUNT_ID]}/ai/v1/embeddings" \
  --header 'Content-Type: application/json' --data '{"model":"@cf/baai/bge-m3","input":["lua"]}' ||
  { semantic=0; echo 'Continuing with keyword search only.' >&2; }
voice=0
if [[ -n ${given[VIENEU_TOKEN]:-} && ${given[VIENEU_URL]:-} == https://* ]]; then
  # A sleeping Space needs a few minutes to wake.
  accepts VieNeu "${given[VIENEU_TOKEN]}" "${given[VIENEU_URL]%/}/gradio_api/info" \
    --fail --retry 12 --retry-delay 15 --retry-all-errors --retry-max-time 240 && voice=1 ||
    echo 'Keeping the built-in voice.' >&2
fi

setting(){ sed -n "s/^$1=//p" .env | tail -n 1; }
providers=$(setting AGRIDO_SECRETS_DIR)/providers
store(){
  local temporary
  temporary=$(mktemp "$providers/.new.XXXXXX")
  printf '%s' "$2" > "$temporary"
  chown 1000:1000 "$temporary"
  chmod 0400 "$temporary"
  mv "$temporary" "$providers/$1"
}
store groq_api_key "${given[GROQ_API_KEY]}"
if [[ -n ${given[EDITOR_GROQ_API_KEY]:-} ]]; then store editor_groq_api_key "${given[EDITOR_GROQ_API_KEY]}"; fi
store openrouter_api_key "${given[OPENROUTER_API_KEY]}"
store cloudflare_api_token "${given[CLOUDFLARE_API_TOKEN]}"
if (( voice )); then store vieneu_token "${given[VIENEU_TOKEN]}"; fi

previous=$(mktemp .env.previous.XXXXXX)
cp .env "$previous"
put(){ sed -i "/^$1=/d" .env; printf '%s=%s\n' "$1" "$2" >> .env; }
files=$(setting COMPOSE_FILE)
[[ -n $files ]] || files=compose.yaml
[[ :$files: == *:compose.ai.yaml:* ]] || files+=:compose.ai.yaml
put COMPOSE_FILE "$files"
put CLOUDFLARE_ACCOUNT_ID "${given[CLOUDFLARE_ACCOUNT_ID]}"
if [[ -n ${given[EDITOR_GROQ_API_KEY]:-} ]]; then put AGRIDO_EDITOR_GROQ_KEY_NAME editor_groq_api_key; fi
put AGRIDO_SEMANTIC_ENABLED $semantic
put AGRIDO_CHATBOT_SEMANTIC_ENABLED $semantic
if (( voice )); then
  put AGRIDO_TTS_ADAPTER vieneu
  put VIENEU_URL "${given[VIENEU_URL]%/}"
  put VIENEU_TRANSPORT gradio
  put VIENEU_TOKEN_FILE /run/providers/vieneu_token
fi
if docker compose config --quiet &&
  docker compose up -d --wait --wait-timeout 180 --force-recreate api worker; then
  rm -f "$previous"
  echo 'AI is on.'
else
  echo 'Services did not become healthy. Restoring the previous settings.' >&2
  cp "$previous" .env
  rm -f "$previous"
  docker compose up -d --wait --wait-timeout 180 --remove-orphans >&2
  exit 1
fi
