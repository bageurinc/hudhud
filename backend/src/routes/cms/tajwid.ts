import { Hono } from 'hono';
import { Env } from '../../types/env';
import { apiResponse } from '../../helpers/response';
import { dashboardAdminAuth } from '../../middleware/dashboardAdminAuth';
import { parseAnotasi } from '../../helpers/tajwid';

/**
 * CMS tajwid: verifikasi dan koreksi hukum tajwid per ayat serta warna/teks legenda, tanpa update aplikasi.
 * Hasil tampil di app lewat GET /quran/tajwid/* (cache edge dinaikkan versinya oleh middleware /cms).
 */
const cmsTajwid = new Hono<{ Bindings: Env }>();
cmsTajwid.use('*', dashboardAdminAuth);

const MAX_BATCH = 100;
const HEX = /^#[0-9a-fA-F]{6}$/;
const text = (v: unknown, max = 300) => (typeof v === 'string' && v.trim() && v.length <= max ? v.trim() : null);

async function body<T>(c: any): Promise<T | null> {
  try { return (await c.req.json()) as T; } catch { return null; }
}

cmsTajwid.get('/hukum', async (c) => {
  const { results } = await c.env.DB.prepare('SELECT * FROM tajwid_hukum ORDER BY urut').all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

type HukumBody = {
  warna_terang?: string; warna_gelap?: string; judul_id?: string; judul_en?: string;
  deskripsi_id?: string; deskripsi_en?: string; aktif?: boolean | number;
};
cmsTajwid.put('/hukum/:kode', async (c) => {
  const kode = c.req.param('kode');
  const b = await body<HukumBody>(c);
  const cur = await c.env.DB.prepare('SELECT * FROM tajwid_hukum WHERE kode = ?').bind(kode).first<any>();
  if (!cur) return apiResponse(c, 404, false, 'Hukum tidak ditemukan');
  if (!b) return apiResponse(c, 400, false, 'Permintaan tidak valid');
  const terang = b.warna_terang ?? cur.warna_terang;
  const gelap = b.warna_gelap ?? cur.warna_gelap;
  if (!HEX.test(terang) || !HEX.test(gelap)) return apiResponse(c, 400, false, 'Warna harus #RRGGBB');
  const f = {
    judul_id: b.judul_id === undefined ? cur.judul_id : text(b.judul_id, 80),
    judul_en: b.judul_en === undefined ? cur.judul_en : text(b.judul_en, 80),
    deskripsi_id: b.deskripsi_id === undefined ? cur.deskripsi_id : text(b.deskripsi_id),
    deskripsi_en: b.deskripsi_en === undefined ? cur.deskripsi_en : text(b.deskripsi_en),
  };
  if (Object.values(f).some((v) => v === null)) return apiResponse(c, 400, false, 'Judul dan deskripsi tidak boleh kosong');
  const aktif = b.aktif === undefined ? cur.aktif : b.aktif ? 1 : 0;
  await c.env.DB.prepare(
    `UPDATE tajwid_hukum SET warna_terang = ?, warna_gelap = ?, judul_id = ?, judul_en = ?, deskripsi_id = ?, deskripsi_en = ?, aktif = ?
      WHERE kode = ?`
  ).bind(terang, gelap, f.judul_id, f.judul_en, f.deskripsi_id, f.deskripsi_en, aktif, kode).run();
  return apiResponse(c, 200, true, 'Tersimpan');
});

/** Progres verifikasi per surah. */
cmsTajwid.get('/ringkasan', async (c) => {
  const { results } = await c.env.DB.prepare(
    `SELECT s.id, s.nama, s.jumlah_ayat AS total,
            COALESCE(SUM(t.diverifikasi), 0) AS diverifikasi,
            COALESCE(SUM(t.sumber = 'manual'), 0) AS diubah
       FROM surah s LEFT JOIN tajwid_ayat t ON t.surah_id = s.id
      GROUP BY s.id ORDER BY s.id`
  ).all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

cmsTajwid.get('/ayat', async (c) => {
  const surah = Number(c.req.query('surah'));
  if (!Number.isInteger(surah) || surah < 1 || surah > 114) return apiResponse(c, 400, false, 'Surah tidak valid');
  const { results } = await c.env.DB.prepare(
    `SELECT a.nomor_ayat AS ayah, a.teks_arab AS arab, t.panjang, t.anotasi, t.sumber, t.diverifikasi, t.catatan
       FROM ayat a LEFT JOIN tajwid_ayat t ON t.surah_id = a.surah_id AND t.nomor_ayat = a.nomor_ayat
      WHERE a.surah_id = ? ORDER BY a.nomor_ayat`
  ).bind(surah).all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

type AyatItem = { surah: number; ayah: number; anotasi?: string; diverifikasi?: boolean | number; catatan?: string | null };
cmsTajwid.put('/ayat', async (c) => {
  const b = await body<{ items: AyatItem[] }>(c);
  if (!b || !Array.isArray(b.items) || !b.items.length || b.items.length > MAX_BATCH) {
    return apiResponse(c, 400, false, 'Permintaan tidak valid');
  }
  const { results: hk } = await c.env.DB.prepare('SELECT urut FROM tajwid_hukum').all<{ urut: number }>();
  const valid = new Set((hk ?? []).map((r) => r.urut));
  const stmts = [];
  for (const it of b.items) {
    if (!Number.isInteger(it?.surah) || it.surah < 1 || it.surah > 114 || !Number.isInteger(it.ayah) || it.ayah < 1) {
      return apiResponse(c, 400, false, 'Item tidak valid');
    }
    const ay = await c.env.DB.prepare('SELECT teks_arab FROM ayat WHERE surah_id = ? AND nomor_ayat = ?')
      .bind(it.surah, it.ayah).first<{ teks_arab: string }>();
    if (!ay) return apiResponse(c, 404, false, `Ayat ${it.surah}:${it.ayah} tidak ada`);
    const cur = await c.env.DB.prepare('SELECT anotasi, diverifikasi, catatan FROM tajwid_ayat WHERE surah_id = ? AND nomor_ayat = ?')
      .bind(it.surah, it.ayah).first<{ anotasi: string; diverifikasi: number; catatan: string | null }>();
    if (!cur && it.anotasi === undefined) return apiResponse(c, 400, false, `Anotasi ${it.surah}:${it.ayah} belum ada`);
    const anotasi = it.anotasi === undefined ? cur?.anotasi ?? '' : it.anotasi;
    if (parseAnotasi(anotasi, ay.teks_arab.length, valid) === null) {
      return apiResponse(c, 400, false, `Anotasi ${it.surah}:${it.ayah} tidak valid`);
    }
    const catatan = it.catatan === undefined ? cur?.catatan ?? null : (it.catatan || '').slice(0, 500) || null;
    const ver = it.diverifikasi === undefined ? cur?.diverifikasi ?? 0 : it.diverifikasi ? 1 : 0;
    const manual = it.anotasi !== undefined && it.anotasi !== (cur?.anotasi ?? null);
    stmts.push(c.env.DB.prepare(
      `INSERT INTO tajwid_ayat (surah_id, nomor_ayat, panjang, anotasi, sumber, diverifikasi, catatan, diubah)
       VALUES (?, ?, ?, ?, ?, ?, ?, datetime('now'))
       ON CONFLICT(surah_id, nomor_ayat) DO UPDATE SET
         panjang = excluded.panjang, anotasi = excluded.anotasi,
         sumber = CASE WHEN ? = 1 THEN 'manual' ELSE tajwid_ayat.sumber END,
         diverifikasi = excluded.diverifikasi, catatan = excluded.catatan, diubah = excluded.diubah`
    ).bind(it.surah, it.ayah, ay.teks_arab.length, anotasi, manual ? 'manual' : 'mesin', ver, catatan, manual ? 1 : 0));
  }
  await c.env.DB.batch(stmts);
  return apiResponse(c, 200, true, 'Tersimpan', { saved: stmts.length });
});

export default cmsTajwid;
