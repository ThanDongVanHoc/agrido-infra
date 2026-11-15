import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, writeFileSync, copyFileSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const pins = (sha) => `WEB_IMAGE=ghcr.io/thandongvanhoc/agrido-web:sha-${sha}
API_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-api:sha-${sha}
WORKER_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-worker:sha-${sha}
MIGRATOR_IMAGE=ghcr.io/thandongvanhoc/agrido-backend-migrator:sha-${sha}
`;
for (const fail of [false, true])
  test(
    fail
      ? 'rollout failure restores old pins and application images'
      : 'successful rollout records new pins',
    { skip: process.platform === 'win32' },
    () => {
      const root = mkdtempSync(path.join(tmpdir(), 'agrido-deploy-test-'));
      try {
        mkdirSync(path.join(root, 'scripts'));
        mkdirSync(path.join(root, 'bin'));
        const old = pins('a'.repeat(40)),
          next = pins('b'.repeat(40));
        writeFileSync(path.join(root, '.env'), 'AGRIDO_DOMAIN=example.test\n');
        writeFileSync(path.join(root, '.release.env'), old);
        writeFileSync(path.join(root, 'candidate.env'), next);
        copyFileSync(
          'scripts/validate-release.mjs',
          path.join(root, 'scripts/validate-release.mjs'),
        );
        writeFileSync(path.join(root, 'scripts/backup.sh'), '#!/bin/sh\nexit 0\n');
        writeFileSync(path.join(root, 'bin/curl'), '#!/bin/sh\nexit 0\n', { mode: 0o755 });
        writeFileSync(
          path.join(root, 'bin/docker'),
          [
            '#!/bin/bash',
            'echo "$*" >> "$AGRIDO_ROOT/docker.log"',
            'if [[ ${FAIL_ROLLOUT:-} == 1 && "$*" == *candidate.env* && "$*" == *"up -d --wait --wait-timeout 180 web"* ]]; then exit 1; fi',
          ].join('\n') + '\n',
          { mode: 0o755 },
        );
        const result = spawnSync(
          'bash',
          [path.resolve('scripts/deploy.sh'), path.join(root, 'candidate.env')],
          {
            env: {
              ...process.env,
              AGRIDO_ROOT: root,
              PATH: path.join(root, 'bin') + path.delimiter + process.env.PATH,
              FAIL_ROLLOUT: fail ? '1' : '0',
            },
            encoding: 'utf8',
            timeout: 20000,
          },
        );
        assert.equal(result.status, fail ? 1 : 0, result.stderr);
        assert.equal(readFileSync(path.join(root, '.release.env'), 'utf8'), fail ? old : next);
        if (fail)
          assert.match(
            readFileSync(path.join(root, 'docker.log'), 'utf8'),
            /\.release\.env.*up -d --wait.*web api worker caddy/,
          );
      } finally {
        rmSync(root, { recursive: true, force: true });
      }
    },
  );
