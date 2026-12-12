import { catalogFile, exportCatalog } from '~/apple/catalog';
import { syncSheets } from '~/apple/sheets';
import { PrismaClient } from '~/prisma/client/client';
import { saveJSON } from '~/utils';

const prisma = new PrismaClient();
const catalog = await exportCatalog(prisma).finally(() => prisma.$disconnect());

const songs = catalog.artists.flatMap((artist) => artist.albums.flatMap((album) => album.songs));
const { changed, removed } = await syncSheets(songs);
console.log(`Lead sheets: ${changed.length} updated, ${removed.length} removed`);

saveJSON(catalogFile, catalog);
