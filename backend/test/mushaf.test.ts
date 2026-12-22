import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';

it('mode madinah indonesia dan tajwid memakai gambar R2 dengan origin Worker', async () => {
  const DB = createD1();
  await DB.prepare(
    `INSERT INTO mushaf_pages (mode, sequence, page_number, surah_name, image_url) VALUES
      ('madinah', 1, 1, 'Al-Fatihah', '/media/mushaf/madinah/001.png'),
      ('madinah', 620, 604, 'An-Nas', '/media/mushaf/madinah/604.png'),
      ('indonesia', 1, 1, 'Al-Fatihah', 'https://nos.wjv-1.neo.id/marbot/quran/indonesia/001.webp'),
      ('tajwid', 1, 1, 'Al-Fatihah', 'https://nos.wjv-1.neo.id/marbot/quran/tajwid-indonesia/001.webp')`
  ).run();
  await DB.exec(readFileSync(join(__dirname, '../migrations/0008_mushaf_madinah_r2.sql'), 'utf8'));
  await DB.exec(readFileSync(join(__dirname, '../migrations/0018_mushaf_gambar_r2.sql'), 'utf8'));
  const env = { DB, JWT_SECRET: 'x' };
  const madinah: any = await (await app.request('https://api.test/api/v1/mushaf/madinah/pages', {}, env)).json();
  expect(madinah.data.map((p: any) => p.file)).toEqual([
    'https://api.test/media/mushaf/madinah/001.webp',
    'https://api.test/media/mushaf/madinah/604.webp',
  ]);
  const indo: any = await (await app.request('https://api.test/api/v1/mushaf/indonesia/pages', {}, env)).json();
  expect(indo.data[0].file).toBe('https://api.test/media/mushaf/indonesia/001.webp');
  const tajwid: any = await (await app.request('https://api.test/api/v1/mushaf/tajwid/pages', {}, env)).json();
  expect(tajwid.data[0].file).toBe('https://api.test/media/mushaf/tajwid/001.webp');
});

// Penjagaan: seed dan migrasi tidak boleh menulis host media lama lagi (migrasi UPDATE 0018 saja yang menyebutnya).
it('seed dan migrasi tidak menunjuk ke host media lama', async () => {
  const { readdirSync } = await import('node:fs');
  const files = [
    ...readdirSync(join(__dirname, '../seeds')).map((f) => join(__dirname, '../seeds', f)),
    ...readdirSync(join(__dirname, '../migrations')).filter((f) => !f.startsWith('0018')).map((f) => join(__dirname, '../migrations', f)),
  ].filter((f) => f.endsWith('.sql'));
  const bad = files.filter((f) => /nos\.wjv-1\.neo\.id|ginteknologi\.workers\.dev/.test(readFileSync(f, 'utf8')));
  expect(bad).toEqual([]);
});
