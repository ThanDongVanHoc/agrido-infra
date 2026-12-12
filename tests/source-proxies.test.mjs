import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parse } from 'yaml';
test('VPS source policy is shared by API and worker and both can reach internal proxies', () => {
  const base = parse(readFileSync('compose.yaml', 'utf8'));
  const proxies = parse(readFileSync('compose.source-proxies.yaml', 'utf8'), { merge: true });
  assert.equal(
    base.services.api.environment.INGEST_APPROVED_CONNECTORS,
    base.services.worker.environment.INGEST_APPROVED_CONNECTORS,
  );
  assert.equal(
    proxies.services.api.environment.INGEST_APPROVED_CONNECTORS,
    proxies.services.worker.environment.INGEST_APPROVED_CONNECTORS,
  );
  for (const name of ['api', 'worker'])
    assert.ok(Object.hasOwn(proxies.services[name].networks, 'proxy_net'));
  assert.equal(proxies.networks.proxy_net.internal, true);
  for (const name of [
    'source-open-meteo',
    'source-nchmf',
    'source-world-bank',
    'source-farm-news',
  ]) {
    assert.ok(Object.hasOwn(proxies.services[name].networks, 'proxy_net'));
    assert.equal(proxies.services[name].ports, undefined);
  }
  assert.equal(base.services.api.networks.includes('worker_egress'), false);
});

