import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { parse } from 'yaml';

test('the street map is served read-only and samples can be switched off', () => {
  const { services } = parse(readFileSync('compose.yaml', 'utf8'));
  assert.ok(
    services.caddy.volumes.some((volume) => /^\$\{AGRIDO_MAP_DIR.*:\/srv\/map:ro$/.test(volume)),
  );
  for (const name of ['api', 'worker'])
    assert.equal(services[name].environment.AGRIDO_MARKET_SAMPLES, '${AGRIDO_MARKET_SAMPLES:-1}');
  const caddy = readFileSync('caddy/Caddyfile', 'utf8');
  assert.match(caddy, /handle_path \/map\/\* \{\s+root \* \/srv\/map/);
  assert.ok(caddy.indexOf('/map/*') < caddy.indexOf('reverse_proxy web:3000'));
});
