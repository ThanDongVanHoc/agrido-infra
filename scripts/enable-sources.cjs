// Run inside the API container after `npm run db:seed` in the migrator image.
// Checks each paused catalog source with a preview crawl and switches on those that answer.
const { randomUUID } = require('node:crypto');
const { createPrismaClient } = require('/app/dist/src/platform/database/prisma-client.js');
const { IngestionStore } = require('/app/dist/src/modules/ingestion/adapters/ingestion-store.js');
const {
  connectorPolicy,
  connectorReadiness,
} = require('/app/dist/src/modules/ingestion/adapters/source-capabilities.js');

const label = 'deployment';
const finished = ['SUCCEEDED', 'FAILED', 'PARTIAL', 'CANCELLED'];

async function main() {
  const db = createPrismaClient();
  const store = new IngestionStore(db);
  try {
    const paused = (
      await db.source.findMany({
        where: { isEnabled: false, archivedAt: null },
        orderBy: { slug: 'asc' },
      })
    ).filter(({ connectorKey }) => connectorPolicy(connectorKey));
    const waiting = [];
    for (const source of paused) {
      const { ready, code } = await connectorReadiness(source.connectorKey);
      if (!ready) {
        console.log(source.name + ': ' + code);
        continue;
      }
      const run = await db.$transaction((tx) =>
        store.createRun(tx, source, 'deployment-' + randomUUID(), 'PREVIEW', 'MANUAL'),
      );
      waiting.push({ source, jobId: run.jobRunId });
    }
    const deadline = Date.now() + 240_000;
    while (waiting.length && Date.now() < deadline) {
      await new Promise((resolve) => setTimeout(resolve, 2000));
      for (const entry of [...waiting]) {
        const job = await db.jobRun.findUniqueOrThrow({ where: { id: entry.jobId } });
        if (!finished.includes(job.status)) continue;
        waiting.splice(waiting.indexOf(entry), 1);
        if (job.status !== 'SUCCEEDED') {
          console.log(entry.source.name + ': ' + (job.errorCode ?? job.status));
          continue;
        }
        const { lockVersion } = await db.source.findUniqueOrThrow({
          where: { id: entry.source.id },
        });
        await store.patch(
          entry.source.id,
          { id: null },
          { expectedVersion: lockVersion, isEnabled: true },
        );
        await db.auditEvent.create({
          data: {
            actorLabel: label,
            action: 'ingestion.source_enabled',
            entityType: 'Source',
            entityId: entry.source.id,
          },
        });
        console.log(entry.source.name + ': on');
      }
    }
    for (const { source } of waiting) console.log(source.name + ': still checking, left paused');
  } finally {
    await db.$disconnect();
  }
}
main().catch((error) => {
  console.error(error.code || error.message);
  process.exitCode = 1;
});
