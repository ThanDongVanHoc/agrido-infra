#!/usr/bin/env bash
# Makes the key that signs notices to phones and turns them on. The key stays on this machine and
# is never shown. An existing one is kept: with a new key every phone would have to ask again.
set -euo pipefail
umask 077
(( EUID == 0 )) || { echo 'Run as root on the VPS' >&2; exit 1; }
cd "${AGRIDO_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
setting(){ sed -n "s/^$1=//p" .env | tail -n 1; }
secrets=$(setting AGRIDO_SECRETS_DIR)
[[ -d $secrets ]] || { echo 'AGRIDO_SECRETS_DIR is not a directory' >&2; exit 1; }
if [[ ! -s $secrets/push_key ]]; then
  temporary=$(mktemp "$secrets/.new.XXXXXX")
  trap 'rm -f "$temporary"' EXIT
  # The private number of a P-256 key: 32 bytes after the marker "priv" in OpenSSL's DER form.
  openssl ecparam -name prime256v1 -genkey -noout -outform DER |
    tail -c +8 | head -c 32 | base64 -w0 | tr '+/' '-_' | tr -d '=' > "$temporary"
  [[ $(wc -c < "$temporary") == 43 ]] || { echo 'Could not make the key' >&2; exit 1; }
  chown 1000:1000 "$temporary"
  chmod 0400 "$temporary"
  mv "$temporary" "$secrets/push_key"
fi
files=$(setting COMPOSE_FILE)
files=${files:-compose.yaml}
if [[ :$files: != *:compose.push.yaml:* ]]; then
  temporary_env=$(mktemp .env.XXXXXX)
  grep -v '^COMPOSE_FILE=' .env > "$temporary_env" || true
  printf 'COMPOSE_FILE=%s\n' "$files:compose.push.yaml" >> "$temporary_env"
  chown --reference=.env "$temporary_env"
  chmod --reference=.env "$temporary_env"
  mv "$temporary_env" .env
fi
echo 'Notices are ready. Run: docker compose up -d api worker'
