import { describe, expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';

const TOKEN = 'cms-secret-token';
const mk = () => ({ DB: createD1(), JWT_SECRET: 'x', CMS_ADMIN_TOKEN: TOKEN }) as any;
const call = (env: any, path: string, init: RequestInit & { token?: string | null; json?: unknown } = {}) => {
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  if (init.token !== null) headers.Authorization = `Bearer ${init.token ?? TOKEN}`;
  return app.request(`http://w/api/v1/cms${path}`, {
    method: init.method ?? 'GET',
    headers,
    body: init.json === undefined ? undefined : JSON.stringify(init.json),
  }, env);
};

describe('CMS auth', () => {
  it('menolak tanpa token dan token salah, menerima CMS_ADMIN_TOKEN', async () => {
    const env = mk();
    expect((await call(env, '/terjemahan/languages', { token: null })).status).toBe(401);
    expect((await call(env, '/terjemahan/languages', { token: 'salah' })).status).toBe(503); // tak ada URL dashboard
    expect((await call(env, '/terjemahan/languages')).status).toBe(200);
  });
});

describe('CMS terjemahan', () => {
  it('ayat: simpan, baca, hapus (teks kosong)', async () => {
    const env = mk();
    await env.DB.prepare("INSERT INTO surah (id, nama, asma, jumlah_ayat, tipe) VALUES (1,'Al-Fatihah','x',7,'mekah')").run();
    await env.DB.prepare("INSERT INTO ayat (surah_id, nomor_ayat, teks_arab, terjemahan) VALUES (1,1,'ب','Dengan nama Allah')").run();
    const put = await call(env, '/terjemahan/ayat', { method: 'PUT', json: { lang: 'fr', items: [{ surah: 1, ayah: 1, text: ' Au nom de Dieu ' }] } });
    expect(put.status).toBe(200);
    let got: any = await (await call(env, '/terjemahan/ayat?surah=1&lang=fr')).json();
    expect(got.data[0]).toMatchObject({ ayah: 1, base: 'Dengan nama Allah', text: 'Au nom de Dieu' });
    const langs: any = await (await call(env, '/terjemahan/languages')).json();
    expect(langs.data.some((l: any) => l.lang === 'fr')).toBe(true);
    await call(env, '/terjemahan/ayat', { method: 'PUT', json: { lang: 'fr', items: [{ surah: 1, ayah: 1, text: '' }] } });
    got = await (await call(env, '/terjemahan/ayat?surah=1&lang=fr')).json();
    expect(got.data[0].text).toBeNull();
  });

  it('menolak bahasa id dan kode tidak valid', async () => {
    const env = mk();
    for (const lang of ['id', 'x', 'EN US', "en'; drop"]) {
      const r = await call(env, '/terjemahan/ayat', { method: 'PUT', json: { lang, items: [{ surah: 1, ayah: 1, text: 'a' }] } });
      expect(r.status).toBe(400);
    }
  });

  it('konten: hanya tabel daftar putih; simpan terjemahan doa', async () => {
    const env = mk();
    expect((await call(env, '/terjemahan/konten/users?lang=en')).status).toBe(404);
    expect((await call(env, '/terjemahan/konten/constructor?lang=en')).status).toBe(404);
    await env.DB.prepare("INSERT INTO doa (id, judul, teks_arab, terjemahan) VALUES (5,'Doa Makan','x','Ya Allah')").run();
    const put = await call(env, '/terjemahan/konten/doa', { method: 'PUT', json: { lang: 'en', items: [{ id: 5, field: 'judul', text: 'Eating Dua' }] } });
    expect(put.status).toBe(200);
    const bad = await call(env, '/terjemahan/konten/doa', { method: 'PUT', json: { lang: 'en', items: [{ id: 5, field: 'teks_arab', text: 'x' }] } });
    expect(bad.status).toBe(400);
    const got: any = await (await call(env, '/terjemahan/konten/doa?lang=en&q=Makan')).json();
    expect(got.data.total).toBe(1);
    expect(got.data.items[0].fields).toEqual([
      { field: 'judul', base: 'Doa Makan', text: 'Eating Dua' },
      { field: 'terjemahan', base: 'Ya Allah', text: null },
    ]);
  });

  it('hadits dan kisah', async () => {
    const env = mk();
    await env.DB.prepare("INSERT INTO hadits_konten (namaTabel, NoHdt, Isi_Arab, Isi_Indonesia) VALUES ('bukhari', 1, 'a', 'niat')").run();
    await call(env, '/terjemahan/hadits', { method: 'PUT', json: { lang: 'en', items: [{ kitab: 'bukhari', no: 1, text: 'intentions' }] } });
    const h: any = await (await call(env, '/terjemahan/hadits?kitab=bukhari&lang=en')).json();
    expect(h.data.items[0]).toMatchObject({ no: 1, base: 'niat', text: 'intentions' });

    await env.DB.prepare("INSERT INTO kisah_kategori (id, slug, nama, urutan) VALUES (1,'nabi','Nabi',1)").run();
    await env.DB.prepare("INSERT INTO kisah (id, kategori_id, slug) VALUES (1,1,'s')").run();
    await env.DB.prepare("INSERT INTO kisah_terjemahan VALUES (1,'id','Judul','R','Isi','Rujukan')").run();
    const put = await call(env, '/terjemahan/kisah/1/en', { method: 'PUT', json: { judul: 'Title', isi: 'Body' } });
    expect(put.status).toBe(200);
    const k: any = await (await call(env, '/terjemahan/kisah?lang=en')).json();
    expect(k.data[0]).toMatchObject({ base_judul: 'Judul', judul: 'Title', translated: 1 });
    await call(env, '/terjemahan/kisah/1/en', { method: 'PUT', json: {} });
    const k2: any = await (await call(env, '/terjemahan/kisah?lang=en')).json();
    expect(k2.data[0].translated).toBe(0);
  });
});

describe('CMS mushaf', () => {
  it('daftar surah dan ringkasan halaman', async () => {
    const env = mk();
    await env.DB.prepare("INSERT INTO surah (id, nama, asma, jumlah_ayat, tipe) VALUES (1,'Al-Fatihah','x',7,'mekah')").run();
    await env.DB.prepare("INSERT INTO mushaf_pages VALUES ('indonesia',1,1,'Al-Fatihah','https://x/1.webp')").run();
    const box = [10, 10, 50, 900];
    const put = await call(env, '/mushaf/indonesia/pages/1/ayahs', {
      method: 'PUT', json: { surah: 1, ayah: 1, bounding_box: box, marker_box: [10, 850, 50, 900], highlight_boxes: [box] },
    });
    expect(put.status).toBe(200);
    let sum: any = await (await call(env, '/mushaf/indonesia/summary')).json();
    expect(sum.data).toEqual([{ id: 1, published: 0, draft: 1 }]);
    await call(env, '/mushaf/indonesia/pages/1/ayahs/1/1/publish', { method: 'POST' });
    sum = await (await call(env, '/mushaf/indonesia/summary')).json();
    expect(sum.data).toEqual([{ id: 1, published: 1, draft: 0 }]);
    const s: any = await (await call(env, '/mushaf/surah')).json();
    expect(s.data[0].jumlah_ayat).toBe(7);
  });
});
