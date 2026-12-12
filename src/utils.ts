import { readFileSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';

export const ICLOUD_DIR = path.join(
  os.homedir(),
  'Documents',
  'Scores',
  'Lead Sheets',
  'Grateful Dead'
);

export function loadEnvFileIfPresent(file = '.env') {
  try {
    process.loadEnvFile(file);
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code !== 'ENOENT') {
      throw error;
    }
  }
}

export function readJSON(file: string) {
  return JSON.parse(readFileSync(file, { encoding: 'utf-8' }));
}

export function saveJSON(file: string, data: unknown) {
  writeFileSync(file, JSON.stringify(data, null, 2));
}
