# AgriDo staging

The staging VPS runs Web, API, Worker, Caddy, PostgreSQL and Redis. A separate Compose project runs the log collector, Loki, Grafana, Prometheus, node exporter, blackbox exporter and NGINX OTLP ingress. Grafana binds to loopback on port 3300. Operators can use an SSH tunnel with their VPS account. Container logs are rotated on the host and forwarded via a bounded persistent collector queue. PostgreSQL is the source of truth for audit events.

## Release

Publish the tested commits using each application repository's release workflow. Update the four commit-tagged images in `releases/staging.env` on `main`. The staging deployment workflow verifies the manifest, uses restricted SSH and pulls GHCR images with the short-lived GitHub Actions token. The deploy script backs up the active database and media, applies forward migrations, verifies Web and API readiness and waits for PostgreSQL, Redis and Worker health. Database migrations should remain compatible with the previous images across rollback.

## Separate production stack

On the shared VPS, `scripts/prepare-production.sh agrido.id.vn releases/staging.env` can start an isolated production stack from already pulled, tested release images. It creates a separate database, queue and media directory, and leaves public ingress to the existing edge. Verify provider credentials and backup before adding the production hostname to the edge. `caddy/Caddyfile.shared-edge` uses separate upstreams for staging and production.

## Backup and restore

The staging timer runs at 19:45 UTC with up to 90 seconds of jitter. It saves a PostgreSQL dump and media archives to the encrypted Restic repository on the VPS. UpCloud also schedules the VPS backup separately. The drill script restores into a temporary PostgreSQL container with no network, extracts both archives and verifies the checksums of READY audio objects. A production release requires an independently managed off-host backup and an external uptime probe.

## Provider modes

Staging supports the test RSS connector and live Open-Meteo forecasts for Cần Thơ and Đắk Lắk. Forecasts use dates in Viet Nam and keep one source record per location and day. The worker takes the approved connector keys from `INGEST_APPROVED_CONNECTORS`. Set `AGRIDO_WORKER_EGRESS_INTERNAL=false` to give only the worker outbound connectivity on a dedicated network. Database and queue networks remain internal. Confirm that the staging rollout is serving the updated Compose file before enabling sources.

For each new source, use Preview then enable it. Verify that a scheduled run saves records before authoring public content. Open-Meteo's free endpoint is for non-commercial use. For deployments that qualify under those terms, explicitly set `OPEN_METEO_ACCESS_MODE=non-commercial`. For other production uses, the worker uses the customer endpoint and reads its key from `providers/open_meteo_api_key` under the secrets directory. Forecast articles keep the source name and the CC BY 4.0 attribution. [Open-Meteo terms](https://open-meteo.com/en/terms)

The extractive summary adapter and Vietnamese eSpeak NG voice run locally. In production, select them explicitly with `AGRIDO_SUMMARY_ADAPTER=extractive` and `AGRIDO_TTS_ADAPTER=espeak-ng`. Biên tập viên still review article text, audio and citations before publication. Staging password recovery continues to use its private test mailbox for `example.test` accounts. To use Resend in production, set `AGRIDO_MAIL_ADAPTER=resend` and `AGRIDO_MAIL_FROM` to an email at a verified domain, and put the key in `providers/resend_api_key` readable by Worker UID 1000. Check delivery to a designated test inbox before inviting readers.
