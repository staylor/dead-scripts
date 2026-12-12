import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const TOKEN_LIFETIME_SECONDS = 180 * 24 * 60 * 60;

function encodeBase64Url(value: object): string {
  return Buffer.from(JSON.stringify(value)).toString('base64url');
}

export const generateToken = () => {
  const kid = process.env.APPLE_MUSIC_KEY_ID;
  if (!kid) {
    throw new Error('APPLE_MUSIC_KEY_ID must be set');
  }
  const issuer = process.env.APPLE_MUSIC_TEAM_ID;
  if (!issuer) {
    throw new Error('APPLE_MUSIC_TEAM_ID must be set');
  }
  const keyName = process.env.APPLE_MUSIC_AUTH_KEY_PATH;
  if (!keyName) {
    throw new Error(
      'APPLE_MUSIC_AUTH_KEY_PATH must be set to the relative path of the AuthKey.p8 file'
    );
  }

  const keyFile = path.resolve(process.cwd(), keyName);
  const privateKey = fs.readFileSync(keyFile, 'utf8');
  const now = Math.floor(Date.now() / 1000);

  const header = encodeBase64Url({ alg: 'ES256', kid, typ: 'JWT' });
  const payload = encodeBase64Url({ iss: issuer, iat: now, exp: now + TOKEN_LIFETIME_SECONDS });
  const signingInput = `${header}.${payload}`;
  const signature = crypto
    .sign('sha256', Buffer.from(signingInput), {
      key: privateKey,
      dsaEncoding: 'ieee-p1363',
    })
    .toString('base64url');

  return `${signingInput}.${signature}`;
};
