// Run inside the production API container with five login records on stdin.
const { readFileSync } = require('node:fs');
const { createPrismaClient } = require('/app/dist/src/platform/database/prisma-client.js');
const { identitySecrets } = require('/app/dist/src/modules/identity/adapters/identity-secrets.js');

async function run() {
  if (process.env.AGRIDO_ENVIRONMENT !== 'production' || process.env.AGRIDO_PUBLIC_ORIGIN !== 'https://agrido.id.vn') {
    throw new Error('This operation requires the AgriDo production API.');
  }
  const records = JSON.parse(readFileSync(0, 'utf8'));
  if (!Array.isArray(records) || records.length !== 5 || new Set(records.map(({ email }) => email)).size !== 5) {
    throw new Error('Five distinct administrator records are required.');
  }
  const db = createPrismaClient();
  try {
    const prepared = [];
    for (const { email, displayName, password } of records) {
      if (!/^[a-z]+@agrido\.id\.vn$/.test(email) || typeof displayName !== 'string' ||
          !displayName.trim() || displayName.length > 100 || !/^[A-Za-z0-9_-]{32}$/.test(password)) {
        throw new Error('Invalid administrator record.');
      }
      prepared.push({ email, displayName, password, passwordHash: await identitySecrets.password(password) });
    }
    await db.$transaction(async (tx) => {
      for (const { email, displayName, password, passwordHash } of prepared) {
        const current = await tx.user.findUnique({ where: { email }, include: { roles: true } });
        if (current) {
          if (current.status !== 'ACTIVE' || !current.roles.some(({ role }) => role === 'ADMIN') ||
              !await identitySecrets.matches(password, current.passwordHash)) {
            throw new Error('An existing account conflicts with the requested bootstrap.');
          }
          continue;
        }
        const user = await tx.user.create({
          data: { email, displayName, passwordHash, roles: { create: [{ role: 'ADMIN' }, { role: 'READER' }] } },
        });
        await tx.auditEvent.create({
          data: { actorLabel: 'production-bootstrap', action: 'account.admin_created', entityType: 'User', entityId: user.id },
        });
      }
    });
    console.log('Verified five active production administrator accounts.');
  } finally {
    await db.$disconnect();
  }
}

run().catch((error) => {
  console.error(error.code || error.message);
  process.exitCode = 1;
});
