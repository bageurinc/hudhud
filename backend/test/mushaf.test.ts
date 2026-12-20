import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';

it('mode madinah memakai gambar R2 dengan origin Worker; indonesia tetap', async () => {
  const DB = createD1();
  await DB.prepare(
    `INSERT INTO mushaf_pages (mode, sequence, page_number, surah_name, image_url) VALUES
      ('madinah', 1, 1, 'Al-Fatihah', 'https://nos.wjv-1.neo.id/marbot/quran/madinah/001.png'),
      ('madinah', 620, 604, 'An-Nas', 'https://nos.wjv-1.neo.id/marbot/quran/madinah/604.png'),
      ('indonesia', 1, 1, 'Al-Fatihah', 'https://nos.wjv-1.neo.id/marbot/quran/indonesia/001.webp')`
  ).run();
  await DB.exec(readFileSync(join(__dirname, '../migrations/0008_mushaf_madinah_r2.sql'), 'utf8'));
  const env = { DB, JWT_SECRET: 'x' };
  const madinah: any = await (await app.request('https://api.test/api/v1/mushaf/madinah/pages', {}, env)).json();
  expect(madinah.data.map((p: any) => p.file)).toEqual([
    'https://api.test/media/mushaf/madinah/001.webp',
    'https://api.test/media/mushaf/madinah/604.webp',
  ]);
  const indo: any = await (await app.request('https://api.test/api/v1/mushaf/indonesia/pages', {}, env)).json();
  expect(indo.data[0].file).toBe('https://nos.wjv-1.neo.id/marbot/quran/indonesia/001.webp');
});
