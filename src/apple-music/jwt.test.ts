import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import test from 'node:test';

import { generateToken } from './jwt';

test('signs a valid ES256 Apple Music JWT using built-in node:crypto', async (t) => {
  const root = await mkdtemp(path.join(tmpdir(), 'jwt-'));
  const keyPath = path.join(root, 'AuthKey.p8');
  const { privateKey, publicKey } = crypto.generateKeyPairSync('ec', {
    namedCurve: 'prime256v1',
  });
  await writeFile(keyPath, privateKey.export({ type: 'pkcs8', format: 'pem' }));

  const previous = {
    APPLE_MUSIC_KEY_ID: process.env.APPLE_MUSIC_KEY_ID,
    APPLE_MUSIC_TEAM_ID: process.env.APPLE_MUSIC_TEAM_ID,
    APPLE_MUSIC_AUTH_KEY_PATH: process.env.APPLE_MUSIC_AUTH_KEY_PATH,
  };
  process.env.APPLE_MUSIC_KEY_ID = 'KEY1234567';
  process.env.APPLE_MUSIC_TEAM_ID = 'TEAM123456';
  process.env.APPLE_MUSIC_AUTH_KEY_PATH = keyPath;

  t.after(async () => {
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
    await rm(root, { recursive: true, force: true });
  });

  const token = generateToken();
  const parts = token.split('.');
  assert.equal(parts.length, 3);

  const header = JSON.parse(Buffer.from(parts[0], 'base64url').toString('utf8'));
  const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
  assert.deepEqual(header, { alg: 'ES256', kid: 'KEY1234567', typ: 'JWT' });
  assert.equal(payload.iss, 'TEAM123456');
  assert.equal(payload.exp - payload.iat, 180 * 24 * 60 * 60);

  const verified = crypto.verify(
    'sha256',
    Buffer.from(`${parts[0]}.${parts[1]}`),
    { key: publicKey, dsaEncoding: 'ieee-p1363' },
    Buffer.from(parts[2], 'base64url')
  );
  assert.equal(verified, true);
});

test('reports the exact missing APPLE_MUSIC_AUTH_KEY_PATH variable name', (t) => {
  const previous = {
    APPLE_MUSIC_KEY_ID: process.env.APPLE_MUSIC_KEY_ID,
    APPLE_MUSIC_TEAM_ID: process.env.APPLE_MUSIC_TEAM_ID,
    APPLE_MUSIC_AUTH_KEY_PATH: process.env.APPLE_MUSIC_AUTH_KEY_PATH,
  };
  process.env.APPLE_MUSIC_KEY_ID = 'KEY1234567';
  process.env.APPLE_MUSIC_TEAM_ID = 'TEAM123456';
  delete process.env.APPLE_MUSIC_AUTH_KEY_PATH;

  t.after(() => {
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
  });

  assert.throws(() => generateToken(), /APPLE_MUSIC_AUTH_KEY_PATH must be set/);
});
