import { describe, expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';

describe('hadits ?lang=en', () => {
  it('detail dan cari memakai terjemahan Inggris bila ada, kalau tidak Indonesia', async () => {
    const env: any = { DB: createD1(), JWT_SECRET: 'x' };
    await env.DB.prepare(
      `INSERT INTO hadits_konten (namaTabel, NoHdt, Isi_Arab, Isi_Indonesia) VALUES
        ('arbain', 16, 'ar', 'Janganlah engkau marah'), ('bukhari', 1, 'ar', 'Hanya dengan niat')`
    ).run();
    const get = async (p: string) => (await app.request(`http://w/api/v1${p}`, {}, env)).json() as Promise<any>;
    expect((await get('/hadits/detail/arbain')).data[0].Isi_Indonesia).toBe('Janganlah engkau marah');
    expect((await get('/hadits/detail/arbain?lang=en')).data[0].Isi_Indonesia).toMatch(/Do not become angry/);
    expect((await get('/hadits/detail/bukhari?lang=en')).data[0].Isi_Indonesia).toBe('Hanya dengan niat');
    expect((await get('/hadits/detail/arbain?lang=en')).data[0].bahasa).toBe('en');
    expect((await get('/hadits/detail/bukhari?lang=en')).data[0].bahasa).toBe('id');
    expect((await get('/hadits/detail/arbain')).data[0].bahasa).toBeUndefined();
    expect((await get('/hadits/search?q=become%20angry&lang=en')).data).toHaveLength(1);
    expect((await get('/hadits/search?q=become%20angry')).data).toHaveLength(0);

    // bahasa baru cukup INSERT baris, tanpa perubahan skema/kode
    await env.DB.prepare(`INSERT INTO hadits_terjemahan (namaTabel, NoHdt, lang, isi) VALUES ('bukhari', 1, 'zh', '行为取决于动机')`).run();
    const zh = (await get('/hadits/detail/bukhari?lang=zh')).data[0];
    expect([zh.Isi_Indonesia, zh.bahasa]).toEqual(['行为取决于动机', 'zh']);
    expect((await get('/hadits/detail/arbain?lang=zh')).data[0].bahasa).toBe('id');
    expect((await get('/hadits/detail/arbain?lang=en%27%3B--')).data[0].bahasa).toBeUndefined();
  });
});

describe('konten server multi bahasa (?lang=)', () => {
  it('doa, dzikir, artikel, kategori memakai konten_terjemahan; kisah memakai locale; fallback Indonesia', async () => {
    const env: any = { DB: createD1(), JWT_SECRET: 'x' };
    const db = env.DB;
    await db.prepare(`INSERT INTO doa_kategori (id, nama) VALUES (1, 'Harian')`).run();
    await db.prepare(`INSERT INTO doa (id, kategori_id, judul, teks_arab, terjemahan) VALUES (1, 1, 'Doa Makan', 'ar', 'Ya Allah berkahilah'), (2, 1, 'Doa Tidur', 'ar', 'Dengan namaMu')`).run();
    await db.prepare(`INSERT INTO artikel_kategori (id, nama, slug) VALUES (1, 'Umum', 'umum')`).run();
    await db.prepare(`INSERT INTO artikel (id, kategori_id, judul, slug, konten) VALUES (1, 1, 'Judul ID', 's', 'Isi ID')`).run();
    await db.prepare(`INSERT OR REPLACE INTO konten_terjemahan (tabel, ref_id, field, lang, isi) VALUES
      ('doa', 1, 'judul', 'en', 'Dua before eating'), ('doa', 1, 'terjemahan', 'en', 'O Allah, bless it'),
      ('doa_kategori', 1, 'nama', 'en', 'Daily'), ('artikel', 1, 'judul', 'en', 'Title EN'), ('artikel', 1, 'konten', 'en', 'Body EN'),
      ('artikel_kategori', 1, 'nama', 'en', 'General')`).run();
    const get = async (p: string) => (await app.request(`http://w/api/v1${p}`, {}, env)).json() as Promise<any>;

    expect((await get('/doa/detail/1')).data.judul).toBe('Doa Makan');
    const en = (await get('/doa/detail/1?lang=en')).data;
    expect([en.judul, en.arti, en.bahasa]).toEqual(['Dua before eating', 'O Allah, bless it', 'en']);
    const list = (await get('/doa/list/1?lang=en')).data;
    expect(list.map((d: any) => d.bahasa)).toEqual(['en', 'id']);
    expect((await get('/doa/category?lang=en')).data[0].nama).toBe('Daily');

    const a = (await get('/artikel/detail/1?lang=en')).data;
    expect([a.judul, a.isi, a.category_artikel.nama]).toEqual(['Title EN', 'Body EN', 'General']);
    expect((await get('/artikel?lang=en')).data[0].konten).toBe('Body EN');
    expect((await get('/artikel/detail/1?lang=zh')).data.judul).toBe('Judul ID');

    await db.prepare(`INSERT INTO kisah_kategori (id, slug, nama, urutan) VALUES (1, 'nabi', 'Nabi', 1)`).run();
    await db.prepare(`INSERT INTO kisah (id, kategori_id, slug, status, published_at) VALUES (1, 1, 'adam', 'published', '2026-01-01')`).run();
    await db.prepare(`INSERT INTO kisah_terjemahan (kisah_id, locale, judul, ringkasan, isi, rujukan) VALUES
      (1, 'id', 'Adam', 'ring', 'isi', 'rujuk'), (1, 'en', 'Adam EN', 'sum', 'body', 'ref')`).run();
    expect((await get('/kisah/1')).data.judul).toBe('Adam');
    const k = (await get('/kisah/1?lang=en')).data;
    expect([k.judul, k.isi, k.bahasa]).toEqual(['Adam EN', 'body', 'en']);
    expect((await get('/kisah?lang=en')).data[0].judul).toBe('Adam EN');
    expect((await get('/kisah?lang=zh')).data[0].bahasa).toBe('id');
  });
});
