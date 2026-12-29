import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { parse } from 'yaml';

const caddy = readFileSync('caddy/Caddyfile', 'utf8');
const { services, volumes } = parse(readFileSync('compose.yaml', 'utf8'));

test('a crowd waits for a moment instead of being turned away', () => {
  // Every way to a server goes through the one that remembers addresses and queues.
  assert.equal(caddy.match(/reverse_proxy/g).length, 1);
  assert.match(caddy, /dynamic a \{[\s\S]*?refresh 5s/);
  assert.match(caddy, /lb_try_duration 20s/);
  assert.match(caddy, /import to api 4000/);
});

test('fixed files are written by the web server and only read by the entry server', () => {
  assert.ok('web_static' in volumes);
  assert.ok(services.web.volumes.includes('web_static:/srv/static'));
  assert.ok(services.caddy.volumes.includes('web_static:/srv/static:ro'));
  // A file that is not there yet is asked for from the web server, so this comes before it.
  assert.match(caddy, /@still \{[^}]*file \{\s+root \/srv\/static/);
  assert.ok(caddy.indexOf('handle @still') < caddy.indexOf('import to web 3000'));
});

test('visitors go before work in the background', () => {
  const share = (name) => services[name].cpu_shares ?? 1024;
  for (const name of ['caddy', 'web', 'api', 'postgres', 'redis'])
    assert.ok(share(name) > share('worker'), name);
});
