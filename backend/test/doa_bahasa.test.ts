import { describe, expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';

describe('doa per bahasa yang berdiri sendiri (doa_bahasa)', () => {
  it('bahasa dengan konten sendiri dilayani apa adanya; bahasa lain tetap Indonesia + terjemahan', async () => {
    const env: any = { DB: createD1(), JWT_SECRET: 'x' };
    const db = env.DB;
    await db.prepare(`INSERT INTO doa_kategori (id, nama) VALUES (1, 'Harian')`).run();
    await db.prepare(`INSERT INTO doa (id, kategori_id, judul, teks_arab, terjemahan) VALUES (1, 1, 'Doa Makan', 'ar', 'Ya Allah berkahilah')`).run();
    await db.prepare(`INSERT INTO doa_bahasa_kategori (id, lang, urutan, nama) VALUES (1000, 'en', 1, 'When waking up'), (1001, 'en', 2, 'Before sleeping')`).run();
    await db.prepare(`INSERT INTO doa_bahasa (id, lang, kategori_id, ref, urutan, judul, teks_arab, teks_latin, terjemahan, riwayat) VALUES
      (100001, 'en', 1000, 'hisn:1', 1, 'When waking up', 'ar1', 'Alhamdu', 'Praise is to Allah', 'Al-Bukhari'),
      (100002, 'en', 1001, 'hisn:2', 1, 'Before sleeping', 'ar2', 'Bismika', 'In Your name', 'Muslim')`).run();
    const get = async (p: string) => (await app.request(`http://w/api/v1${p}`, {}, env)).json() as Promise<any>;

    // Indonesia dan bahasa tanpa konten sendiri: tabel lama
    expect((await get('/doa/category')).data.map((k: any) => k.nama)).toEqual(['Harian']);
    expect((await get('/doa/category?lang=zh')).data.map((k: any) => k.nama)).toEqual(['Harian']);
    expect((await get('/doa/list/1?lang=zh')).data[0].judul).toBe('Doa Makan');

    // Inggris: daftar sendiri, hanya yang ada
    const cat = (await get('/doa/category?lang=en')).data;
    expect(cat.map((k: any) => [k.id, k.nama, k.bahasa])).toEqual([[1000, 'When waking up', 'en'], [1001, 'Before sleeping', 'en']]);
    const list = await get('/doa/list/1000?lang=en');
    expect(list.data).toHaveLength(1);
    expect([list.data[0].judul, list.data[0].arab, list.data[0].latin, list.data[0].arti, list.data[0].riwayat, list.data[0].bahasa])
      .toEqual(['When waking up', 'ar1', 'Alhamdu', 'Praise is to Allah', 'Al-Bukhari', 'en']);
    expect(list.totalPages).toBe(1);
    expect((await get('/doa/list/1000?lang=en&search=Praise')).data).toHaveLength(1);
    expect((await get('/doa/list/1000?lang=en&search=zzz')).data).toHaveLength(0);
    // ID unik lintas bahasa: detail dan kategori tidak butuh ?lang
    expect((await get('/doa/detail/100002')).data.arti).toBe('In Your name');
    expect((await get('/doa/category/1001')).data.nama).toBe('Before sleeping');
    expect((await get('/doa?lang=en')).data.map((d: any) => d.id)).toEqual([100001, 100002]);
    expect((await get('/doa')).data.map((d: any) => d.id)).toEqual([1]);
    expect((await get('/doa/bahasa')).data).toEqual([{ lang: 'en', kategori: 2, doa: 2 }]);
  });
});
