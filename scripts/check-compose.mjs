import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { parse } from 'yaml';
const config = parse(readFileSync('compose.yaml', 'utf8'));
for (const name of ['api', 'worker', 'postgres', 'redis', 'vieneu'])
  assert.equal(config.services[name].ports, undefined, `${name} must not publish host ports`);
for (const name of ['web', 'api', 'worker', 'postgres', 'redis', 'vieneu']) {
  assert.ok(config.services[name].healthcheck);
  assert.ok(config.services[name].mem_limit);
  assert.ok(config.services[name].logging);
}
assert.equal(config.networks.data_net.internal, true);
assert.equal(config.networks.tts_net.internal, true);
assert.deepEqual(config.services.vieneu.networks, ['tts_net']);
assert.deepEqual(config.services.vieneu.profiles, ['vieneu']);
assert.ok(config.services.worker.networks.worker_egress);
for (const service of ['web', 'api', 'postgres', 'redis', 'migrator']) {
  const networks = config.services[service].networks;
  assert.ok(!Object.hasOwn(networks, 'worker_egress') && !networks.includes?.('worker_egress'));
}
assert.match(config.services.api.image, /API_IMAGE/);
assert.match(config.services.worker.image, /WORKER_IMAGE/);
assert.match(config.services.migrator.image, /MIGRATOR_IMAGE/);
const ai = parse(readFileSync('compose.ai.yaml', 'utf8'), { merge: true });
for (const name of ['api', 'worker']) {
  assert.match(ai.services[name].environment.GROQ_API_KEY_FILE, /^\/run\/secrets\//);
  assert.equal(ai.services[name].ports, undefined);
}
assert.deepEqual(Object.keys(ai.services.api.networks), ['ai_egress']);
const single = parse(readFileSync('compose.single-vm.yaml', 'utf8'));
assert.equal(single.services.studio.ports, undefined);
assert.equal(single.services.studio.network_mode, 'service:web');
const voice = parse(
  readFileSync('compose.local-voice.yaml', 'utf8').replace('!reset ', ''),
).services;
assert.deepEqual(Object.keys(voice), ['vieneu', 'hearing', 'api']);
for (const name of ['vieneu', 'hearing']) {
  assert.equal(voice[name].ports, undefined);
  assert.ok(voice[name].mem_limit);
}
// Recordings go in and text comes out. It has no secret, no disk and no way to the internet.
assert.deepEqual(voice.hearing.networks, ['tts_net']);
assert.equal(voice.hearing.read_only, true);
for (const key of ['secrets', 'volumes', 'environment'])
  assert.equal(voice.hearing[key], undefined);
assert.deepEqual(Object.keys(voice.api.networks), ['tts_net']);
const push = parse(readFileSync('compose.push.yaml', 'utf8'));
for (const name of ['api', 'worker'])
  assert.deepEqual(push.services[name].secrets, ['push_key']);
assert.match(push.secrets.push_key.file, /^\$\{AGRIDO_SECRETS_DIR/);
console.log('Compose ownership, health and exposure checks passed');
