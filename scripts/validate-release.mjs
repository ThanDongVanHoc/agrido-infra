import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
export function validateRelease(text) {
  const values = {};
  for (const line of text.split(/\r?\n/)) {
    if (!line.trim() || line.startsWith('#')) continue;
    const index = line.indexOf('=');
    if (index < 1) throw new Error('Invalid release line');
    const key = line.slice(0, index),
      value = line.slice(index + 1);
    if (Object.hasOwn(values, key)) throw new Error('Duplicate release key');
    values[key] = value;
  }
  const keys = ['WEB_IMAGE', 'API_IMAGE', 'WORKER_IMAGE', 'MIGRATOR_IMAGE'];
  if (Object.keys(values).length !== 4 || !keys.every((k) => values[k]))
    throw new Error('Require exactly four image references');
  const images = {
    WEB_IMAGE: 'agrido-web',
    API_IMAGE: 'agrido-backend-api',
    WORKER_IMAGE: 'agrido-backend-worker',
    MIGRATOR_IMAGE: 'agrido-backend-migrator',
  };
  const commits = {};
  for (const key of keys) {
    const match = values[key].match(
      new RegExp('^ghcr\\.io/thandongvanhoc/' + images[key] + ':sha-([0-9a-f]{40})$'),
    );
    if (!match || /^0+$/.test(match[1]))
      throw new Error('Image must use a real immutable commit tag');
    commits[key] = match[1];
  }
  if (commits.API_IMAGE !== commits.WORKER_IMAGE || commits.API_IMAGE !== commits.MIGRATOR_IMAGE)
    throw new Error('Backend API/worker/migrator must share one release');
  return values;
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    validateRelease(readFileSync(process.argv[2], 'utf8'));
    console.log('Release pins valid');
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
