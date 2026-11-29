#!/usr/bin/env bash
set -euo pipefail
umask 077
[[ ${EUID} == 0 && $# == 1 ]]
cd /opt/agrido-infra
grep -qx 'AGRIDO_PROJECT_NAME=agrido-staging' .env
IFS=' ' read -r key_type key_value _ < "$1"
[[ "$key_type" == ssh-ed25519 && "$key_value" =~ ^[A-Za-z0-9+/=]+$ ]]

if ! id agrido-deploy >/dev/null 2>&1; then
  useradd --home-dir /var/lib/agrido-deploy --shell /bin/bash agrido-deploy
fi
[[ $(getent passwd agrido-deploy | cut -d: -f6) == /var/lib/agrido-deploy ]]
install -d -o root -g root -m 0755 /var/lib/agrido-deploy /var/lib/agrido-deploy/.ssh
printf 'restrict,command="/usr/bin/sudo -n /usr/local/sbin/agrido-staging-deploy" %s %s\n' \
  "$key_type" "$key_value" > /var/lib/agrido-deploy/.ssh/authorized_keys
chown root:root /var/lib/agrido-deploy/.ssh/authorized_keys
chmod 0644 /var/lib/agrido-deploy/.ssh/authorized_keys
install -o root -g root -m 0755 scripts/staging-ssh-deploy.sh /usr/local/sbin/agrido-staging-deploy
sudoers_file=$(mktemp)
trap 'rm -f -- "$sudoers_file"' EXIT
printf '%s\n' 'agrido-deploy ALL=(root) NOPASSWD: /usr/local/sbin/agrido-staging-deploy ""' > "$sudoers_file"
visudo -cf "$sudoers_file" >/dev/null
install -o root -g root -m 0440 "$sudoers_file" /etc/sudoers.d/91-agrido-staging-deploy

# The trial uses provider disk snapshots and a verified local Restic checkpoint before every migration.
# Production continues to require an independent Restic destination.
install -d -o root -g root -m 0700 /var/backups/agrido/staging-restic /var/backups/agrido/staging-dumps
if [[ ! -s /etc/agrido/staging-restic-password ]]; then
  openssl rand -hex 32 > /etc/agrido/staging-restic-password
fi
chmod 0600 /etc/agrido/staging-restic-password
printf '%s\n' \
  'RESTIC_REPOSITORY=/var/backups/agrido/staging-restic' \
  'RESTIC_PASSWORD_FILE=/etc/agrido/staging-restic-password' > /etc/agrido/staging-backup.env
chmod 0600 /etc/agrido/staging-backup.env
if [[ ! -f /var/backups/agrido/staging-restic/config ]]; then
  restic -r /var/backups/agrido/staging-restic -p /etc/agrido/staging-restic-password init
fi
touch .staging-only
if [[ ! -f compose.shared-edge.yaml ]]; then
  install -o root -g root -m 0644 caddy/Caddyfile.staging caddy/Caddyfile
fi
ufw allow 80/tcp
ufw allow 443/tcp
printf '%s\n' 'Staging SSH command, local Restic checkpoint and HTTPS firewall configured.'

