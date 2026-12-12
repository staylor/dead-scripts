import { PrismaClient } from '~/prisma/client/client';
import { loadEnvFileIfPresent } from '~/utils';

import { generateToken } from './jwt';
import { duplicateNames, normalizedName, sameName } from './matching';

loadEnvFileIfPresent();

interface Resource {
  id: string;
  attributes: { name: string; artistName?: string };
}

interface SearchResponse {
  results: Partial<Record<'artists' | 'albums', { data: Resource[] }>>;
}

const prisma = new PrismaClient();
const token = generateToken();
let missed = 0;

async function search(type: 'albums' | 'artists', term: string): Promise<Resource[]> {
  // The API rate-limits.
  await new Promise((resolve) => setTimeout(resolve, 1000));

  const url = `https://api.music.apple.com/v1/catalog/us/search?types=${type}&limit=25&term=${encodeURIComponent(term)}`;
  const response = await fetch(url, { headers: { Authorization: `Bearer ${token}` } });
  if (!response.ok) {
    throw new Error(`Searching Apple Music for "${term}" failed with ${response.status}`);
  }
  const { results } = (await response.json()) as SearchResponse;
  return results[type]?.data ?? [];
}

function needsDisambiguation(name: string, names: Set<string>, label = name): boolean {
  if (!names.has(normalizedName(name))) return false;
  missed += 1;
  console.log(
    `🚫 ${label}: multiple catalog entries share "${name}"; set the Apple Music ID manually.`
  );
  return true;
}

async function lookUp(
  name: string,
  candidates: Resource[],
  isMatch: (candidate: Resource) => boolean,
  save: (appleMusicId: string) => Promise<unknown>
) {
  const matches = candidates.filter(isMatch);
  if (matches.length === 1) {
    await save(matches[0].id);
    console.log(`✅ ${name}: ${matches[0].id}`);
    return;
  }

  missed += 1;
  console.log(`🚫 ${name}`);
  for (const { id, attributes } of candidates.slice(0, 5)) {
    console.log(
      `   ${id}  ${[attributes.name, attributes.artistName].filter(Boolean).join(' · ')}`
    );
  }
}

try {
  const artists = await prisma.artist.findMany();
  const singers = await prisma.singer.findMany();
  const ambiguousArtists = duplicateNames(artists);
  const ambiguousSingers = duplicateNames(singers);

  const albums = await prisma.album.findMany({
    where: { appleMusicId: null },
    include: { artist: true },
  });
  for (const album of albums) {
    const artistName = album.artist?.name;
    if (
      artistName &&
      needsDisambiguation(artistName, ambiguousArtists, `${artistName} · ${album.name}`)
    ) {
      continue;
    }
    await lookUp(
      album.name,
      await search('albums', [artistName, album.name].filter(Boolean).join(' ')),
      ({ attributes }) =>
        sameName(attributes.name, album.name) &&
        Boolean(artistName && attributes.artistName && sameName(attributes.artistName, artistName)),
      (appleMusicId) => prisma.album.update({ where: { id: album.id }, data: { appleMusicId } })
    );
  }

  for (const artist of artists) {
    if (artist.appleMusicId || needsDisambiguation(artist.name, ambiguousArtists)) continue;
    await lookUp(
      artist.name,
      await search('artists', artist.name),
      ({ attributes }) => sameName(attributes.name, artist.name),
      (appleMusicId) => prisma.artist.update({ where: { id: artist.id }, data: { appleMusicId } })
    );
  }

  for (const singer of singers) {
    if (singer.appleMusicId || needsDisambiguation(singer.name, ambiguousSingers)) continue;
    await lookUp(
      singer.name,
      await search('artists', singer.name),
      ({ attributes }) => sameName(attributes.name, singer.name),
      (appleMusicId) => prisma.singer.update({ where: { id: singer.id }, data: { appleMusicId } })
    );
  }

  if (missed > 0) {
    console.log(
      `\nSet the ${missed} marked 🚫 in Prisma Studio (pnpm exec prisma studio). Those that aren't on Apple Music can stay empty.`
    );
  }
} finally {
  await prisma.$disconnect();
}
