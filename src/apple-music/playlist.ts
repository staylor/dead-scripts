import { PrismaClient } from '~/prisma/client/client';
import { loadEnvFileIfPresent } from '~/utils';

import { generateToken } from './jwt';
import { matchRecording } from './matching';

loadEnvFileIfPresent();

interface PlaylistTrack {
  id: string;
  type: string;
  attributes: {
    name: string;
    artistName: string;
    albumName: string;
  };
}

interface TrackPage {
  data: PlaylistTrack[];
  next?: string;
}

interface PlaylistResponse {
  data: { relationships?: { tracks?: TrackPage } }[];
}

async function fetchPlaylistTracks(token: string): Promise<PlaylistTrack[]> {
  const playlistID = process.argv[2] ?? 'pl.u-xrY5WFkedj2p';
  const initialUrl = `https://api.music.apple.com/v1/catalog/us/playlists/${encodeURIComponent(playlistID)}?include=tracks`;

  const response = await fetch(initialUrl, {
    headers: { Authorization: `Bearer ${token}` },
  });
  if (!response.ok) {
    throw new Error(`Fetching playlist "${playlistID}" failed with ${response.status}`);
  }
  const { data } = (await response.json()) as PlaylistResponse;
  const tracksRel = data?.[0]?.relationships?.tracks;
  const tracks: PlaylistTrack[] = [...(tracksRel?.data ?? [])];

  let nextPath: string | undefined = tracksRel?.next;
  while (nextPath) {
    const nextUrl = new URL(nextPath, 'https://api.music.apple.com').toString();
    const pageResponse = await fetch(nextUrl, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (!pageResponse.ok) {
      throw new Error(`Fetching playlist page "${nextPath}" failed with ${pageResponse.status}`);
    }
    const page = (await pageResponse.json()) as TrackPage;
    tracks.push(...(page.data ?? []));
    nextPath = page.next;
  }

  return tracks;
}

const prisma = new PrismaClient();
try {
  const tracks = await fetchPlaylistTracks(generateToken());
  const recordings = await prisma.song.findMany({
    select: {
      id: true,
      name: true,
      album: { select: { name: true, artist: { select: { name: true } } } },
    },
  });

  async function updateSong(
    id: string,
    name: string,
    attributes: { artistName: string; albumName: string }
  ) {
    const song = matchRecording(recordings, { ...attributes, name });
    if (!song) {
      console.warn(
        `🚫 ${attributes.artistName} · ${attributes.albumName} · ${name}: no unique match`
      );
      return;
    }
    await prisma.song.update({ where: { id: song.id }, data: { appleMusicId: id } });
    console.log(id, name, '✅');
  }

  for (const track of tracks) {
    if (track.type !== 'songs') continue;
    if (track.attributes.artistName !== 'Grateful Dead') {
      await updateSong(track.id, track.attributes.name, track.attributes);
      continue;
    }
    let name = track.attributes.name;
    if (name.match(/[([]/)) {
      name = name.split(/[([]/)[0].trim();
    }

    if (name === 'Brown-Eyed Woman') {
      name = 'Brown-Eyed Women';
    } else if (name === "That's It For the Other One") {
      name = 'The Other One';
    } else if (name === 'Turn On Your Love Light') {
      name = 'Turn On Your Lovelight';
    } else if (name === "Not Fade Away / Goin' Down the Road Feeling Bad") {
      const names = name.split(' / ');
      for (const title of names) {
        await updateSong(track.id, title, track.attributes);
      }
      continue;
    }

    await updateSong(track.id, name, track.attributes);
  }
} finally {
  await prisma.$disconnect();
}
