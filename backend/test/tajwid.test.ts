import { describe, expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';

const TOKEN = 'cms-secret-token';
const mk = () => ({ DB: createD1(), JWT_SECRET: 'x', CMS_ADMIN_TOKEN: TOKEN }) as any;
const cms = (env: any, path: string, init: { method?: string; json?: unknown; token?: string | null } = {}) =>
  app.request(`http://w/api/v1/cms/tajwid${path}`, {
    method: init.method ?? 'GET',
    headers: {
      'Content-Type': 'application/json',
      ...(init.token === null ? {} : { Authorization: `Bearer ${init.token ?? TOKEN}` }),
    },
    body: init.json === undefined ? undefined : JSON.stringify(init.json),
  }, env);
const pub = (env: any, path: string) => app.request(`http://w/api/v1/quran/tajwid${path}`, {}, env);

const withAyat = async (env: any) => {
  await env.DB.prepare("INSERT INTO surah (id, nama, asma, jumlah_ayat, tipe) VALUES (112,'Al-Ikhlas','x',4,'mekah')").run();
  await env.DB.prepare("INSERT INTO ayat (surah_id, nomor_ayat, teks_arab, terjemahan) VALUES (112,1,'قُلْ هُوَ اللّٰهُ اَحَدٌۚ','x')").run();
};

describe('tajwid: migrasi dan endpoint publik', () => {
  it('hukum: 12 hukum aktif dengan warna dan bahasa', async () => {
    const env = mk();
    const id: any = await (await pub(env, '/hukum')).json();
    expect(id.data).toHaveLength(12);
    expect(id.data[0]).toMatchObject({ kode: 'ghunnah', urut: 1, warna_terang: '#1E8E3E', judul: 'Ghunnah' });
    const en: any = await (await pub(env, '/hukum?lang=en')).json();
    expect(en.data[2].judul).toBe('Idgham with ghunnah');
  });

  it('seed memuat anotasi 6236 ayat bertanda mesin', async () => {
    const env = mk();
    const n = await env.DB.prepare("SELECT COUNT(*) AS n FROM tajwid_ayat WHERE sumber = 'mesin' AND diverifikasi = 0").first();
    expect(n.n).toBe(6236);
    const r: any = await (await pub(env, '/surah/112')).json();
    expect(r.data.surah).toBe(112);
    expect(r.data.ayat).toHaveLength(4);
    expect(r.data.ayat[0].anotasi).toMatch(/^\d+,\d+,\d+/);
  });

  it('surah tidak valid ditolak', async () => {
    expect((await pub(mk(), '/surah/115')).status).toBe(400);
  });
});

describe('CMS tajwid', () => {
  it('menolak tanpa token', async () => {
    expect((await cms(mk(), '/hukum', { token: null })).status).toBe(401);
  });

  it('koreksi ayat: tersimpan, ditandai manual, tampil di endpoint publik', async () => {
    const env = mk();
    await env.DB.prepare('DELETE FROM tajwid_ayat').run();
    await withAyat(env);
    const arab = 'قُلْ هُوَ اللّٰهُ اَحَدٌۚ';
    const put = await cms(env, '/ayat', { method: 'PUT', json: { items: [{ surah: 112, ayah: 1, anotasi: '0,3,7', diverifikasi: true, catatan: 'cek guru' }] } });
    expect(put.status).toBe(200);
    const list: any = await (await cms(env, '/ayat?surah=112')).json();
    expect(list.data[0]).toMatchObject({ ayah: 1, panjang: arab.length, anotasi: '0,3,7', sumber: 'manual', diverifikasi: 1, catatan: 'cek guru' });
    const r: any = await (await pub(env, '/surah/112')).json();
    expect(r.data.ayat[0]).toEqual({ ayah: 1, panjang: arab.length, anotasi: '0,3,7' });
  });

  it('hanya verifikasi: anotasi mesin tidak berubah jadi manual', async () => {
    const env = mk();
    const before = await env.DB.prepare('SELECT anotasi FROM tajwid_ayat WHERE surah_id = 112 AND nomor_ayat = 1').first();
    const ayatLen = await env.DB.prepare('SELECT 1 AS x FROM ayat WHERE surah_id = 112').first();
    if (!ayatLen) await withAyat(env);
    await cms(env, '/ayat', { method: 'PUT', json: { items: [{ surah: 112, ayah: 1, diverifikasi: true }] } });
    const row = await env.DB.prepare('SELECT anotasi, sumber, diverifikasi FROM tajwid_ayat WHERE surah_id = 112 AND nomor_ayat = 1').first();
    expect(row).toMatchObject({ anotasi: before.anotasi, sumber: 'mesin', diverifikasi: 1 });
  });

  it('menolak anotasi tumpang tindih, di luar teks, hukum tak dikenal', async () => {
    const env = mk();
    await withAyat(env);
    for (const anotasi of ['0,5,1;3,8,2', '0,999,1', '0,3,99', '3,3,1', 'abc']) {
      const r = await cms(env, '/ayat', { method: 'PUT', json: { items: [{ surah: 112, ayah: 1, anotasi }] } });
      expect(r.status, anotasi).toBe(400);
    }
  });

  it('hukum: ubah warna dan teks, nonaktif hilang dari endpoint publik', async () => {
    const env = mk();
    const r = await cms(env, '/hukum/ghunnah', { method: 'PUT', json: { warna_terang: '#112233', judul_en: 'Nasal', aktif: false } });
    expect(r.status).toBe(200);
    const pubList: any = await (await pub(env, '/hukum')).json();
    expect(pubList.data.some((h: any) => h.kode === 'ghunnah')).toBe(false);
    const all: any = await (await cms(env, '/hukum')).json();
    expect(all.data[0]).toMatchObject({ kode: 'ghunnah', warna_terang: '#112233', judul_en: 'Nasal', aktif: 0 });
    expect((await cms(env, '/hukum/ghunnah', { method: 'PUT', json: { warna_terang: 'merah' } })).status).toBe(400);
    expect((await cms(env, '/hukum/xx', { method: 'PUT', json: {} })).status).toBe(404);
  });

  it('ringkasan progres per surah', async () => {
    const env = mk();
    const r: any = await (await cms(env, '/ringkasan')).json();
    expect(Array.isArray(r.data)).toBe(true);
  });
});
