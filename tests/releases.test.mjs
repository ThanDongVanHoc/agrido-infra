import { test } from 'node:test';
import assert from 'node:assert/strict';
import { validateRelease } from '../scripts/validate-release.mjs';
const sha = 'a'.repeat(40),
  web = 'b'.repeat(40);
const release = `WEB_IMAGE=ghcr.io/thandongvanhoc/agrido-web:sha-${web}\nAPI_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-api:sha-${sha}\nWORKER_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-worker:sha-${sha}\nMIGRATOR_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-migrator:sha-${sha}`;
test('independent frontend and coordinated backend release', () =>
  assert.ok(validateRelease(release)));
test('reject floating images', () =>
  assert.throws(() => validateRelease(release.replace(`sha-${web}`, 'latest'))));
test('reject mismatched worker release', () =>
  assert.throws(() =>
    validateRelease(
      release.replace(`agrido-backend-worker:sha-${sha}`, `agrido-backend-worker:sha-${web}`),
    ),
  ));
test('reject injected extra configuration', () =>
  assert.throws(() => validateRelease(release + '\nJWT_ACCESS_SECRET=secret')));
