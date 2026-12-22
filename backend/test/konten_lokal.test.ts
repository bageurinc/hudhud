import { describe, expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';

describe('konten lokal di D1 (doa harian, dzikir sesi, tasbih)', () => {
  const env: any = { DB: createD1(), JWT_SECRET: 'x' };
  const get = async (p: string) => (await app.request(`http://w/api/v1${p}`, {}, env)).json() as Promise<any>;

  it('doa harian: Indonesia dasar, Inggris dari konten_terjemahan', async () => {
    const id = (await get('/doa/harian')).data;
    expect(id).toHaveLength(21);
    expect(id[0]).toMatchObject({ slug: 'bangun_tidur', judul: 'Doa Bangun Tidur' });
    const en = (await get('/doa/harian?lang=en')).data;
    expect(en[0].judul).toBe('Dua upon Waking Up');
    expect(en[0].bahasa).toBe('en');
    expect((await get('/doa/harian?lang=zh')).data[0].bahasa).toBe('id');
  });

  it('dzikir sesi per waktu dan tasbih', async () => {
    const pagi = (await get('/doa/dzikir-sesi?waktu=pagi')).data;
    const petang = (await get('/doa/dzikir-sesi?waktu=petang&lang=en')).data;
    expect([pagi.length, petang.length]).toEqual([11, 10]);
    expect(petang[0].judul).toBe('Reciting Ayat Al-Kursi');
    expect(petang[0].target_count).toBe(1);
    const t = (await get('/doa/tasbih?lang=en')).data;
    expect(t).toHaveLength(5);
    expect([t[0].label, t[0].arti]).toEqual(['Subhanallah', 'Glory be to Allah']);
  });

  it('nama bab dan tema hadits diterjemahkan', async () => {
    await env.DB.prepare(`INSERT INTO hadits_bab (namaTabel, urutan, nama, noAwal, noAkhir) VALUES ('bukhari', 1, 'Permulaan Wahyu', 1, 6)`).run();
    await env.DB.prepare(`INSERT INTO konten_terjemahan (tabel, ref_id, field, lang, isi) SELECT 'hadits_bab', id, 'nama', 'en', 'The Beginning of Revelation' FROM hadits_bab`).run();
    expect((await get('/hadits/bab/bukhari?lang=en')).data[0].nama).toBe('The Beginning of Revelation');
    expect((await get('/hadits/bab/bukhari')).data[0].nama).toBe('Permulaan Wahyu');
  });
});
