import { beforeEach, describe, expect, it } from 'vitest';
import app from '../src/index';
import { resetQuranCache } from '../src/routes/quran';
import { tafsirSource } from '../src/helpers/tafsir';
import { juzOf, searchKey } from '../src/helpers/quran';
import { createD1 } from './d1';

let env: any;
let tafsirFetches = 0;
const req = (path: string) => app.request(`http://w/api/v1${path}`, {}, env);
const body = async (path: string) => (await req(path)).json() as Promise<any>;

beforeEach(async () => {
  resetQuranCache();
  env = { DB: createD1(), JWT_SECRET: 'x' };
  const db = env.DB;
  await db.prepare(
    `INSERT INTO surah (id, nama, asma, jumlah_ayat, tipe, arti) VALUES
      (1, 'Al-Fatihah', 'الفاتحة', 7, 'mekah', 'Pembukaan'),
      (2, 'Al-Baqarah', 'البقرة', 286, 'madinah', 'Sapi Betina'),
      (36, 'Yasin', 'يٰسۤ', 83, 'mekah', 'Yasin')`
  ).run();
  for (let i = 1; i <= 7; i++) {
    await db.prepare('INSERT INTO ayat (surah_id, nomor_ayat, teks_arab, teks_latin, terjemahan) VALUES (1, ?, ?, ?, ?)')
      .bind(i, `عربي ${i}`, `latin ${i}`, i === 2 ? 'Segala puji bagi Allah, Tuhan seluruh alam' : `arti ${i}`)
      .run();
  }
  for (const i of [1, 255]) {
    await db.prepare('INSERT INTO ayat (surah_id, nomor_ayat, teks_arab, teks_latin, terjemahan, audio_url) VALUES (2, ?, ?, ?, ?, ?)')
      .bind(i, `بقرة ${i}`, `l ${i}`, i === 255 ? 'Allah, tidak ada tuhan selain Dia. Yang Mahahidup' : 'Alif Lam Mim', i === 1 ? 'https://cdn/x.mp3' : null)
      .run();
  }
  tafsirFetches = 0;
  tafsirSource.fetch = async (surah: number) => {
    tafsirFetches++;
    return Array.from({ length: 7 }, (_, i) => ({ ayah: i + 1, text: `tafsir ${surah}:${i + 1}` }));
  };
});

describe('helper', () => {
  it('searchKey toleran ejaan', () => {
    expect(searchKey('Al Baqarah')).toBe(searchKey('al-baqarah'));
    expect(searchKey('Yaa Siin')).toBe('yasin');
  });
  it('juzOf', () => {
    expect(juzOf(1, 1)).toBe(1);
    expect(juzOf(2, 141)).toBe(1);
    expect(juzOf(2, 142)).toBe(2);
    expect(juzOf(114, 6)).toBe(30);
  });
});

describe('/quran/surah', () => {
  it.each([
    ['al baqarah', ['Al-Baqarah']],
    ['baqarah', ['Al-Baqarah']],
    ['yaa siin', ['Yasin']],
    ['sapi', ['Al-Baqarah']],
    ['36', ['Yasin']],
  ])('cari "%s"', async (q, names) => {
    const b = await body(`/quran/surah?search=${encodeURIComponent(q)}`);
    expect(b.data.map((s: any) => s.nama)).toEqual(names);
  });

  it('daftar lengkap dengan field lama', async () => {
    const b = await body('/quran/surah');
    expect(b.data[0]).toEqual({
      id: 1, nama: 'Al-Fatihah', asma: 'الفاتحة', arab: 'الفاتحة', ayat: 7, tipe: 'mekah', type: 'mekah', arti: 'Pembukaan',
    });
  });

  it('detail: bentuk lama + nomor global dan juz benar', async () => {
    const res = await req('/quran/surah/2');
    expect(res.headers.get('Cache-Control')).toContain('max-age=86400');
    const b: any = await res.json();
    expect(b.data.name.transliteration.id).toBe('Al-Baqarah');
    const [a1, a255] = b.data.list;
    expect(b.data.verses).toEqual(b.data.list);
    expect(a1.number).toEqual({ inSurah: 1, inQuran: 8 });
    expect(a1.audio['ar.alafasy']).toBe('https://cdn/x.mp3');
    expect(a255).toMatchObject({ surat: 2, ayat: 255, juz: 3, arti: { text: expect.stringContaining('Mahahidup') } });
    expect(a255.audio.primary).toBe('https://cdn.equran.id/audio-partial/Misyari-Rasyid-Al-Afasi/002255.mp3');
  });

  it.each(['/quran/surah/0', '/quran/surah/115', '/quran/surah/abc', '/quran/surah/36'])('%s -> 404', async (p) => {
    expect((await req(p)).status).toBe(404);
  });

  it('satu ayat', async () => {
    const b = await body('/quran/surah/1/2');
    expect(b.data).toMatchObject({ surat: 1, ayat: 2, juz: 1, terjemahan: expect.stringContaining('Segala puji') });
    expect((await req('/quran/surah/1/8')).status).toBe(404);
  });
});

describe('/quran/search', () => {
  it('cari terjemahan lintas surah', async () => {
    const b = await body('/quran/search?q=allah');
    expect(b.data.map((r: any) => `${r.surat}:${r.ayat}`)).toEqual(['1:2', '2:255']);
    expect(b.total).toBe(2);
    expect(b.data[1].nama_surat).toBe('Al-Baqarah');
  });
  it('filter surah', async () => {
    const b = await body('/quran/search?q=allah&surah=2');
    expect(b.data.map((r: any) => r.ayat)).toEqual([255]);
  });
  it('rujukan 2:255', async () => {
    const b = await body('/quran/search?q=2:255');
    expect(b.data).toHaveLength(1);
    expect(b.data[0].juz).toBe(3);
  });
  it('kata kunci pendek dan wildcard', async () => {
    expect((await body('/quran/search?q=al')).data).toEqual([]);
    expect((await body('/quran/search?q=%25%25%25')).data).toEqual([]);
  });
});

describe('/quran/tafsir', () => {
  it('mengisi seluruh surah sekali, lalu dari D1', async () => {
    const b = await body('/quran/tafsir/1/3');
    expect(b.data.tafsir[0]).toMatchObject({ source: 'kemenag', text: 'tafsir 1:3' });
    await body('/quran/tafsir/1/7');
    expect(tafsirFetches).toBe(1);
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM tafsir WHERE surah = 1').first('n')).toBe(7);
  });
  it('surah yang dulu terisi setengah dilengkapi', async () => {
    await env.DB.prepare("INSERT INTO tafsir (surah, ayah, source, text) VALUES (1, 1, 'kemenag', 'lama')").run();
    const b = await body('/quran/tafsir/1/5');
    expect(b.data.tafsir[0].text).toBe('tafsir 1:5');
    expect(tafsirFetches).toBe(1);
  });
  it('ayat di luar surah 404, nomor tidak valid 422', async () => {
    expect((await req('/quran/tafsir/1/8')).status).toBe(404);
    expect((await req('/quran/tafsir/0/1')).status).toBe(422);
  });
});

describe('/quran/juz', () => {
  it('30 juz dengan awal/akhir', async () => {
    const b = await body('/quran/juz');
    expect(b.data).toHaveLength(30);
    expect(b.data[0]).toMatchObject({ juz: 1, hal: 1, start: { surah: 1, ayat: 1 }, end: { surah: 2, ayat: 141 } });
  });
  it('juz tidak valid 404', async () => {
    expect((await req('/quran/juz/31')).status).toBe(404);
    expect((await body('/quran/juz/2')).data).toMatchObject({ hal: 22, start: { surah: 2, ayat: 142, nama: 'Al-Baqarah' } });
  });
});

it('random-surah', async () => {
  const b = await body('/quran/random-surah');
  expect(b.data).toHaveProperty('arab');
});

it('alamat tak dikenal 404 JSON', async () => {
  const res = await req('/tidak-ada');
  expect(res.status).toBe(404);
  expect(await res.json()).toMatchObject({ success: false });
});

describe('terjemahan Inggris (?lang=en)', () => {
  it('surah, ayat dan pencarian memakai Saheeh International; tanpa lang tetap Indonesia', async () => {
    const id = await body('/quran/surah/1');
    expect(id.data.verses[1].translation.id).toMatch(/^Segala puji/);
    const en = await body('/quran/surah/1?lang=en');
    expect(en.data.verses[1].translation.en).toMatch(/praise/i);
    expect(en.data.verses[1].arti.text).toMatch(/praise/i);
    expect((await body('/quran/surah/1/2?lang=en')).data.terjemahan).toMatch(/Lord of the worlds/i);
    const s = await body('/quran/search?q=Lord%20of%20the%20worlds&lang=en');
    expect(s.data.some((r: any) => r.surat === 1 && r.ayat === 2)).toBe(true);
    expect((await body('/quran/search?q=Lord%20of%20the%20worlds')).data).toHaveLength(0);

    // bahasa baru cukup INSERT baris di ayat_terjemahan
    await env.DB.prepare(`INSERT INTO ayat_terjemahan (surah_id, nomor_ayat, lang, terjemahan) VALUES (1, 2, 'zh', '赞颂全世界的主')`).run();
    const zh = await body('/quran/surah/1?lang=zh');
    expect(zh.data.verses[1].translation.zh).toBe('赞颂全世界的主');
    expect(zh.data.verses[0].translation.zh).toBe('arti 1');
  });
});
