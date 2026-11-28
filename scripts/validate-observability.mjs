import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {parse} from 'yaml';

const config=parse(readFileSync('compose.observability.yaml','utf8'));
const services=['nginx-otlp','otel-collector','loki','grafana','prometheus','node-exporter','blackbox-exporter'];
assert.deepEqual(Object.keys(config.services),services);
for(const service of services) {
  const spec=config.services[service];
  assert.match(spec.image,/@sha256:[a-f0-9]{64}$/);
  assert.ok(spec.mem_limit);
  assert.ok(spec.cpus);
  assert.equal(spec.privileged,undefined);
  assert.equal(spec.volumes?.some(volume=>volume.includes('docker.sock'))??false,false);
  if(service==='grafana') assert.deepEqual(spec.ports,['127.0.0.1:3300:3000']);
  else assert.equal(spec.ports,undefined);
}
assert.equal(config.networks.internal.internal,true);
console.log('Observability service, image and exposure checks passed');
