#!/usr/bin/env bash
set -euo pipefail
umask 077
(( EUID == 0 )) || { echo 'Run as root' >&2; exit 1; }
domain=${1:?Staging or production hostname is required}
[[ $domain =~ ^[a-zA-Z0-9.-]+$ ]]
dir=${AGRIDO_OBS_DIR:-/etc/agrido/observability}
install -d -m 0755 "$dir" "$dir/metrics"
install -d -m 0700 "$dir/tls"
if [[ ! -e $dir/grafana_password ]]; then openssl rand -hex 32 > "$dir/grafana_password"; fi
chown 472:472 "$dir/grafana_password"
chmod 0400 "$dir/grafana_password"
if [[ ! -e $dir/tls/ca.crt ]]; then
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 365 -subj '/CN=AgriDo OTLP CA' \
    -keyout "$dir/ca.key" -out "$dir/tls/ca.crt"
fi
if [[ ! -e $dir/tls/server.crt ]]; then
  openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj '/CN=nginx-otlp' \
    -keyout "$dir/tls/server.key" -out "$dir/server.csr"
  openssl x509 -req -in "$dir/server.csr" -CA "$dir/tls/ca.crt" -CAkey "$dir/ca.key" -CAcreateserial -days 180 \
    -extfile <(printf '%s\n' 'subjectAltName=DNS:nginx-otlp' 'extendedKeyUsage=serverAuth') -out "$dir/tls/server.crt"
fi
printf -- '- targets:\n  - https://%s/health\n  - https://%s/api/v1/health/ready\n' "$domain" "$domain" > "$dir/probes.yml"
chmod 0644 "$dir/probes.yml"
