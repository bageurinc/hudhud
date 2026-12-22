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

describe('CMS data generik', () => {
  const epoch = async (env: any) => (await env.DB.prepare("SELECT v FROM cms_meta WHERE k='cache_epoch'").first()).v;

  it('daftar tabel: dikelompokkan, tabel token disembunyikan, akun baca-saja', async () => {
    const env = mk();
    const r: any = await (await call(env, '/data/tables')).json();
    const by = Object.fromEntries(r.data.map((t: any) => [t.table, t]));
    expect(by.doa.group).toBe('Doa');
    expect(by.ayat.group).toBe("Al-Qur'an");
    expect(by.users.readOnly).toBe(true);
    expect(by.fcm_tokens).toBeUndefined();
    expect(by.cms_meta).toBeUndefined();
    expect((await call(env, '/data/tables/fcm_tokens/rows')).status).toBe(404);
    expect((await call(env, '/data/tables/sqlite_master/rows')).status).toBe(404);
  });

  it('CRUD doa_kategori: tambah, daftar+cari+filter, edit, hapus, dan cache epoch naik', async () => {
    const env = mk();
    const e0 = await epoch(env);
    const add = await call(env, '/data/tables/doa_kategori/rows', { method: 'POST', json: { values: { nama: 'Makan', icon: 'x' } } });
    expect(add.status).toBe(201);
    const id = ((await add.json()) as any).data.id;
    expect(await epoch(env)).toBe(e0 + 1);

    const list: any = await (await call(env, '/data/tables/doa_kategori/rows?q=Mak&f.icon=x')).json();
    expect(list.data.total).toBe(1);
    expect(list.data.items[0].row).toMatchObject({ id, nama: 'Makan' });

    const edit = await call(env, '/data/tables/doa_kategori/rows', { method: 'PUT', json: { key: { id }, values: { nama: 'Minum' } } });
    expect(edit.status).toBe(200);
    const one: any = await (await call(env, '/data/tables/doa_kategori/row', { method: 'POST', json: { key: { id } } })).json();
    expect(one.data.nama).toBe('Minum');

    const del = await call(env, '/data/tables/doa_kategori/rows', { method: 'DELETE', json: { key: { id } } });
    expect(del.status).toBe(200);
    expect((await call(env, '/data/tables/doa_kategori/rows', { method: 'DELETE', json: { key: { id } } })).status).toBe(404);
  });

  it('validasi: kolom wajib, tipe, kolom tak dikenal, unik', async () => {
    const env = mk();
    const post = (values: any) => call(env, '/data/tables/artikel_kategori/rows', { method: 'POST', json: { values } });
    expect((await post({ nama: 'A' })).status).toBe(400); // slug wajib
    expect((await post({ nama: 'A', slug: 'a', zzz: 1 })).status).toBe(400);
    expect((await post({ nama: 'A', slug: 'a' })).status).toBe(201);
    const dup: any = await (await post({ nama: 'B', slug: 'a' })).json();
    expect(dup.message).toMatch(/sudah dipakai/);
    const bad = await call(env, '/data/tables/doa_harian/rows', { method: 'POST', json: { values: { id: 'abc', slug: 's' } } });
    expect(bad.status).toBe(400);
  });

  it('tabel akun baca-saja; kolom rahasia tidak dikirim dan tidak bisa ditulis', async () => {
    const env = mk();
    await env.DB.prepare("INSERT INTO users (name, email) VALUES ('A','a@x.id')").run();
    const list: any = await (await call(env, '/data/tables/users/rows')).json();
    expect(list.data.total).toBe(1);
    expect(JSON.stringify(list)).not.toMatch(/password|token/i);
    expect((await call(env, '/data/tables/users/rows', { method: 'POST', json: { values: { name: 'B', email: 'b@x.id' } } })).status).toBe(403);
    expect((await call(env, '/data/tables/users/rows', { method: 'DELETE', json: { key: { id: 1 } } })).status).toBe(403);
    await env.DB.prepare("INSERT INTO artikel_kategori (nama, slug) VALUES ('K','k')").run();
    const sch: any = await (await call(env, '/data/tables/users/schema')).json();
    expect(sch.data.columns.some((c: any) => /pass/i.test(c.name))).toBe(false);
  });

  it('tabel berkunci majemuk dan terpotong; tanpa token ditolak', async () => {
    const env = mk();
    const long = 'x'.repeat(500);
    await call(env, '/data/tables/konten_terjemahan/rows', { method: 'POST', json: { values: { tabel: 'doa', ref_id: 1, field: 'judul', lang: 'fr', isi: long } } });
    const list: any = await (await call(env, '/data/tables/konten_terjemahan/rows?f.lang=fr')).json();
    expect(list.data.items[0].truncated).toEqual(['isi']);
    const key = { tabel: 'doa', ref_id: 1, field: 'judul', lang: 'fr' };
    const one: any = await (await call(env, '/data/tables/konten_terjemahan/row', { method: 'POST', json: { key } })).json();
    expect(one.data.isi).toHaveLength(500);
    const d: any = await (await call(env, '/data/tables/konten_terjemahan/distinct?col=lang')).json();
    expect(d.data).toContain('fr');
    expect((await call(env, '/data/tables', { token: null })).status).toBe(401);
  });

  it('GET dan penulisan gagal tidak menaikkan epoch', async () => {
    const env = mk();
    const e0 = await epoch(env);
    await call(env, '/data/tables');
    await call(env, '/data/tables/doa/rows', { method: 'POST', json: { values: {} } });
    expect(await epoch(env)).toBe(e0);
  });
});
