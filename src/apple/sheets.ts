import { readdir, readFile, realpath, rm, writeFile } from 'fs/promises';
import path from 'path';

import { ICLOUD_DIR } from '~/utils';

interface SheetSong {
  slug: string;
  fileName: string | null;
}

function isInside(root: string, file: string): boolean {
  const relative = path.relative(root, file);
  return (
    relative !== '' &&
    relative !== '..' &&
    !relative.startsWith(`..${path.sep}`) &&
    !path.isAbsolute(relative)
  );
}

/**
 * Copies each song's score from iCloud Drive into `Sheets/pdfs`, finding it through
 * `Sheets/schema.json`. The sheets are committed, so files that haven't changed are left
 * untouched.
 */
export async function syncSheets(
  songs: SheetSong[],
  {
    scoresDir = process.env.APPLE_SCORES_DIR || ICLOUD_DIR,
    sheetsDir = path.join(process.cwd(), 'apple', 'Sheets'),
  }: { scoresDir?: string; sheetsDir?: string } = {}
) {
  const schema: Record<string, string> = JSON.parse(
    await readFile(path.join(sheetsDir, 'schema.json'), 'utf8')
  );

  const root = path.resolve(scoresDir);
  const problems: string[] = [];
  const destinations = new Map<string, { slug: string; name: string; source: string }>();
  for (const song of songs) {
    if (!song.fileName) {
      problems.push(`${song.slug} has no fileName`);
      continue;
    }
    if (path.basename(song.fileName) !== song.fileName || !song.fileName.endsWith('.pdf')) {
      problems.push(`${song.slug} needs a PDF filename without directories`);
      continue;
    }
    if (!schema[song.slug]) {
      problems.push(`${song.slug} has no score in Sheets/schema.json`);
      continue;
    }
    const source = path.resolve(root, schema[song.slug]);
    if (!isInside(root, source)) {
      problems.push(`${song.slug} score must stay inside the scores directory`);
      continue;
    }
    const key = song.fileName.normalize().toLowerCase();
    const previous = destinations.get(key);
    if (previous && (previous.source !== source || previous.name !== song.fileName)) {
      problems.push(`${song.slug} and ${previous.slug} would both write ${song.fileName}`);
    } else {
      destinations.set(key, { slug: song.slug, name: song.fileName, source });
    }
  }
  if (problems.length > 0) {
    throw new Error(`Can't update the lead sheets:\n${problems.join('\n')}`);
  }

  if (destinations.size > 0) {
    const realRoot = await realpath(root);
    for (const file of destinations.values()) {
      file.source = await realpath(file.source);
      if (!isInside(realRoot, file.source)) {
        throw new Error(`${file.slug} score must stay inside the scores directory`);
      }
    }
  }

  const pdfsDir = path.join(sheetsDir, 'pdfs');
  const changed: string[] = [];
  const keep = new Set<string>();

  for (const { name, source } of destinations.values()) {
    keep.add(name);
    const score = await readFile(source);
    const destination = path.join(pdfsDir, name);
    const current = await readFile(destination).catch(() => undefined);
    if (!current?.equals(score)) {
      await writeFile(destination, score);
      changed.push(name);
    }
  }

  const removed = (await readdir(pdfsDir)).filter(
    (file) => file.endsWith('.pdf') && !keep.has(file)
  );
  await Promise.all(removed.map((file) => rm(path.join(pdfsDir, file))));

  return { changed, removed };
}
