import path from 'node:path';

import { defineConfig } from 'prisma/config';

export default defineConfig({
  schema: 'schema.prisma',
  migrations: {
    path: path.join('db', 'migrations'),
    seed: 'tsx src/prisma/seed.ts',
  },
  engine: 'classic',
  datasource: {
    url: 'file:dev.db',
  },
});
