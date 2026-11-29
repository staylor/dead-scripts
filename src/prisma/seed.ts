import { catalogFile, restoreCatalog } from '~/apple/catalog';
import { PrismaClient } from '~/prisma/client/client';
import { readJSON } from '~/utils';

const prisma = new PrismaClient();
try {
  await restoreCatalog(prisma, readJSON(catalogFile));
} finally {
  await prisma.$disconnect();
}
