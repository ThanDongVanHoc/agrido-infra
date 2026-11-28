#!/usr/bin/env bash
set -euo pipefail
umask 077

if (( EUID != 0 )); then
  echo "Run as root on the VPS" >&2
  exit 1
fi

secret_dir=${AGRIDO_SECRETS_DIR:-/etc/agrido/prod}
audio_dir=${AGRIDO_AUDIO_DIR:-/var/lib/agrido/prod/audio}
raw_dir=${AGRIDO_RAW_DIR:-/var/lib/agrido/prod/raw}
# Compose runs as the deploy user (UID/GID 1000); it must traverse this host directory.
install -d -m 0710 -o root -g 1000 "$secret_dir"
install -d -m 0750 -o root -g 1000 "$secret_dir/providers"
install -d -m 0750 -o 1000 -g 1000 "$audio_dir" "$audio_dir/published" "$audio_dir/quarantine"
install -d -m 0700 -o 1000 -g 1000 "$raw_dir"
install -d -m 0700 -o 1000 -g 1000 /var/backups/agrido

if [[ ! -e "$secret_dir/postgres_password" ]]; then
  openssl rand -hex 32 > "$secret_dir/postgres_password"
fi
if [[ ! -e "$secret_dir/redis_password" ]]; then
  openssl rand -hex 32 > "$secret_dir/redis_password"
fi
chown 1000:1000 "$secret_dir/postgres_password" "$secret_dir/redis_password"
chmod 0400 "$secret_dir/postgres_password" "$secret_dir/redis_password"

# Redis reads this as an ACL file; only root and the deploy group can traverse its host directory.
printf 'user default on >%s ~* +@all\n' "$(cat "$secret_dir/redis_password")" > "$secret_dir/redis_acl"
chown root:root "$secret_dir/redis_acl"
chmod 0444 "$secret_dir/redis_acl"

for name in reset_envelope_key page_cursor_key; do
  if [[ ! -e "$secret_dir/$name" ]]; then
    openssl rand -hex 32 > "$secret_dir/$name"
  fi
  chown 1000:1000 "$secret_dir/$name"
  chmod 0400 "$secret_dir/$name"
done
echo "Provisioned secrets and data directories. Configure off-host restic backup before production traffic."
