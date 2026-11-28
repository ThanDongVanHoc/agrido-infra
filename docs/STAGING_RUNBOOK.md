# AgriDo staging

The staging VPS runs Web, API, Worker, Caddy, PostgreSQL and Redis. A separate Compose project runs the log collector, Loki, Grafana, Prometheus, node exporter, blackbox exporter and NGINX OTLP ingress. Grafana binds to loopback on port 3300. Operators can use an SSH tunnel with their VPS account. Container logs are rotated on the host and forwarded via a bounded persistent collector queue. PostgreSQL is the source of truth for audit events.

## Release

Publish the tested commits using each application repository's release workflow. Update the four commit-tagged images in `releases/staging.env`. The staging branch deploy workflow verifies the manifest, uses restricted SSH and pulls GHCR images with the short-lived GitHub Actions token. The deploy script backs up the active database and media, applies forward migrations, verifies Web and API readiness and waits for PostgreSQL, Redis and Worker health. Database migrations should remain compatible with the previous images across rollback.

## Backup and restore

The staging timer runs at 19:45 UTC with up to 90 seconds of jitter. It saves a PostgreSQL dump and media archives to the encrypted Restic repository on the VPS. UpCloud also schedules the VPS backup separately. The drill script restores into a temporary PostgreSQL container with no network, extracts both archives and verifies the checksums of READY audio objects. A production release requires an independently managed off-host backup and an external uptime probe.

## Provider modes

Staging uses a test RSS connector, an extractive summary adapter, Vietnamese audio synthesis through eSpeak NG, and a private test mailbox restricted to `example.test` addresses. Synthetic data can validate the full flow without live credentials. External ingestion must be configured for approved sources. Production still requires real summary, speech and mail connectors, provider credentials and limits, and operational acceptance with those providers.
