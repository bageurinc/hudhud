import { Hono } from 'hono';
import { Env } from '../../types/env';
import { apiResponse } from '../../helpers/response';
import { dashboardAdminAuth } from '../../middleware/dashboardAdminAuth';

/**
 * CMS terjemahan multi bahasa. Bahasa dasar (Indonesia) tetap di tabel aslinya dan hanya dibaca di sini;
 * yang ditulis adalah baris bahasa lain di ayat_terjemahan, hadits_terjemahan, konten_terjemahan dan kisah_terjemahan.
 * Teks kosong pada PUT = hapus terjemahan itu (aplikasi kembali ke Indonesia).
 */
const cmsTerjemahan = new Hono<{ Bindings: Env }>();
cmsTerjemahan.use('*', dashboardAdminAuth);

const LANG_RE = /^[a-z]{2,3}(-[a-z0-9]{2,8})?$/;
const lang = (raw: string | undefined) => {
  const l = (raw || '').toLowerCase();
  return LANG_RE.test(l) && l !== 'id' ? l : null;
};
const MAX_BATCH = 100;
const MAX_TEXT = 200_000;
const KITAB_RE = /^[a-z0-9_-]{1,40}$/i;

async function body<T>(c: any): Promise<T | null> {
  try { return (await c.req.json()) as T; } catch { return null; }
}

/** Daftar bahasa yang sudah punya terjemahan (gabungan semua tabel). */
cmsTerjemahan.get('/languages', async (c) => {
  const { results } = await c.env.DB.prepare(
    `SELECT lang, SUM(n) AS total FROM (
       SELECT lang, COUNT(*) AS n FROM ayat_terjemahan GROUP BY lang
       UNION ALL SELECT lang, COUNT(*) FROM hadits_terjemahan GROUP BY lang
       UNION ALL SELECT lang, COUNT(*) FROM konten_terjemahan GROUP BY lang
       UNION ALL SELECT locale, COUNT(*) FROM kisah_terjemahan WHERE locale != 'id' GROUP BY locale
     ) GROUP BY lang ORDER BY lang`
  ).all<{ lang: string; total: number }>();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

// ── Al-Qur'an ──

cmsTerjemahan.get('/ayat/surah', async (c) => {
  const { results } = await c.env.DB.prepare('SELECT id, nama, asma, jumlah_ayat FROM surah ORDER BY id').all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

cmsTerjemahan.get('/ayat', async (c) => {
  const surah = Number(c.req.query('surah'));
  const l = lang(c.req.query('lang'));
  if (!Number.isInteger(surah) || surah < 1 || surah > 114) return apiResponse(c, 400, false, 'Surah tidak valid');
  if (!l) return apiResponse(c, 400, false, 'Kode bahasa tidak valid');
  const { results } = await c.env.DB.prepare(
    `SELECT a.nomor_ayat AS ayah, a.teks_arab AS arab, a.terjemahan AS base, t.terjemahan AS text
       FROM ayat a LEFT JOIN ayat_terjemahan t
         ON t.surah_id = a.surah_id AND t.nomor_ayat = a.nomor_ayat AND t.lang = ?
      WHERE a.surah_id = ? ORDER BY a.nomor_ayat`
  ).bind(l, surah).all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

type AyatItem = { surah: number; ayah: number; text: string };
cmsTerjemahan.put('/ayat', async (c) => {
  const b = await body<{ lang: string; items: AyatItem[] }>(c);
  const l = lang(b?.lang);
  if (!b || !l || !Array.isArray(b.items) || !b.items.length || b.items.length > MAX_BATCH) {
    return apiResponse(c, 400, false, 'Permintaan tidak valid');
  }
  const stmts = [];
  for (const it of b.items) {
    if (!Number.isInteger(it?.surah) || it.surah < 1 || it.surah > 114 || !Number.isInteger(it.ayah) || it.ayah < 1 ||
        typeof it.text !== 'string' || it.text.length > MAX_TEXT) {
      return apiResponse(c, 400, false, 'Item tidak valid');
    }
    const text = it.text.trim();
    stmts.push(text
      ? c.env.DB.prepare('INSERT OR REPLACE INTO ayat_terjemahan (surah_id, nomor_ayat, lang, terjemahan) VALUES (?, ?, ?, ?)')
          .bind(it.surah, it.ayah, l, text)
      : c.env.DB.prepare('DELETE FROM ayat_terjemahan WHERE surah_id = ? AND nomor_ayat = ? AND lang = ?')
          .bind(it.surah, it.ayah, l));
  }
  await c.env.DB.batch(stmts);
  return apiResponse(c, 200, true, 'Terjemahan ayat tersimpan', { saved: stmts.length });
});

// ── Hadits ──

cmsTerjemahan.get('/hadits/kitab', async (c) => {
  const { results } = await c.env.DB.prepare(
    'SELECT namaTabel AS kitab, longNama AS nama, hadits AS jumlah FROM had_imam ORDER BY imamSorting, imamId'
  ).all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

cmsTerjemahan.get('/hadits', async (c) => {
  const kitab = c.req.query('kitab') || '';
  const l = lang(c.req.query('lang'));
  const page = Math.max(1, parseInt(c.req.query('page') || '1', 10) || 1);
  const size = Math.min(50, Math.max(1, parseInt(c.req.query('size') || '20', 10) || 20));
  if (!KITAB_RE.test(kitab)) return apiResponse(c, 400, false, 'Kitab tidak valid');
  if (!l) return apiResponse(c, 400, false, 'Kode bahasa tidak valid');
  const total = await c.env.DB.prepare('SELECT COUNT(*) AS n FROM hadits_konten WHERE namaTabel = ?')
    .bind(kitab).first<{ n: number }>();
  const { results } = await c.env.DB.prepare(
    `SELECT k.NoHdt AS no, k.Isi_Arab AS arab, k.Isi_Indonesia AS base, t.isi AS text
       FROM hadits_konten k LEFT JOIN hadits_terjemahan t
         ON t.namaTabel = k.namaTabel AND t.NoHdt = k.NoHdt AND t.lang = ?
      WHERE k.namaTabel = ? ORDER BY k.NoHdt LIMIT ? OFFSET ?`
  ).bind(l, kitab, size, (page - 1) * size).all();
  return apiResponse(c, 200, true, 'Success', { total: total?.n ?? 0, page, size, items: results ?? [] });
});

type HaditsItem = { kitab: string; no: number; text: string };
cmsTerjemahan.put('/hadits', async (c) => {
  const b = await body<{ lang: string; items: HaditsItem[] }>(c);
  const l = lang(b?.lang);
  if (!b || !l || !Array.isArray(b.items) || !b.items.length || b.items.length > MAX_BATCH) {
    return apiResponse(c, 400, false, 'Permintaan tidak valid');
  }
  const stmts = [];
  for (const it of b.items) {
    if (typeof it?.kitab !== 'string' || !KITAB_RE.test(it.kitab) || !Number.isInteger(it.no) || it.no < 1 ||
        typeof it.text !== 'string' || it.text.length > MAX_TEXT) {
      return apiResponse(c, 400, false, 'Item tidak valid');
    }
    const text = it.text.trim();
    stmts.push(text
      ? c.env.DB.prepare('INSERT OR REPLACE INTO hadits_terjemahan (namaTabel, NoHdt, lang, isi) VALUES (?, ?, ?, ?)')
          .bind(it.kitab, it.no, l, text)
      : c.env.DB.prepare('DELETE FROM hadits_terjemahan WHERE namaTabel = ? AND NoHdt = ? AND lang = ?')
          .bind(it.kitab, it.no, l));
  }
  await c.env.DB.batch(stmts);
  return apiResponse(c, 200, true, 'Terjemahan hadits tersimpan', { saved: stmts.length });
});

// ── Konten server (konten_terjemahan) ──

/** Daftar putih tabel dan kolomnya (nama ini dipakai di SQL, jadi hanya dari sini). */
const KONTEN: Record<string, { label: string; title: string; fields: string[] }> = {
  doa: { label: 'Doa', title: 'judul', fields: ['judul', 'terjemahan'] },
  doa_kategori: { label: 'Kategori doa', title: 'nama', fields: ['nama'] },
  dzikir: { label: 'Dzikir', title: 'judul', fields: ['judul', 'terjemahan'] },
  doa_harian: { label: 'Doa harian', title: 'judul', fields: ['judul', 'arti'] },
  dzikir_sesi: { label: 'Dzikir pagi/petang', title: 'judul', fields: ['judul', 'arti', 'faedah'] },
  tasbih_frasa: { label: 'Tasbih', title: 'label', fields: ['arti'] },
  artikel: { label: 'Artikel', title: 'judul', fields: ['judul', 'konten'] },
  artikel_kategori: { label: 'Kategori artikel', title: 'nama', fields: ['nama'] },
  hadits_bab: { label: 'Bab hadits', title: 'nama', fields: ['nama'] },
  hadits_tema: { label: 'Tema hadits', title: 'nama', fields: ['nama'] },
};

cmsTerjemahan.get('/konten', (c) =>
  apiResponse(c, 200, true, 'Success', Object.entries(KONTEN).map(([tabel, v]) => ({ tabel, label: v.label, fields: v.fields })))
);

cmsTerjemahan.get('/konten/:tabel', async (c) => {
  const tabel = c.req.param('tabel');
  const def = Object.prototype.hasOwnProperty.call(KONTEN, tabel) ? KONTEN[tabel] : null;
  const l = lang(c.req.query('lang'));
  if (!def) return apiResponse(c, 404, false, 'Tabel tidak dikenal');
  if (!l) return apiResponse(c, 400, false, 'Kode bahasa tidak valid');
  const page = Math.max(1, parseInt(c.req.query('page') || '1', 10) || 1);
  const size = Math.min(50, Math.max(1, parseInt(c.req.query('size') || '20', 10) || 20));
  const q = (c.req.query('q') || '').trim();
  const where = q ? `WHERE ${def.title} LIKE ? ESCAPE '\\'` : '';
  const like = `%${q.replace(/[\\%_]/g, '\\$&')}%`;
  const bindQ = q ? [like] : [];
  const total = await c.env.DB.prepare(`SELECT COUNT(*) AS n FROM ${tabel} ${where}`).bind(...bindQ).first<{ n: number }>();
  const { results } = await c.env.DB.prepare(
    `SELECT id, ${def.fields.join(', ')} FROM ${tabel} ${where} ORDER BY id LIMIT ? OFFSET ?`
  ).bind(...bindQ, size, (page - 1) * size).all<Record<string, any>>();
  const rows = results ?? [];
  const tr = new Map<string, string>();
  if (rows.length) {
    const { results: trs } = await c.env.DB.prepare(
      `SELECT ref_id, field, isi FROM konten_terjemahan WHERE tabel = ? AND lang = ? AND ref_id IN (${rows.map(() => '?').join(',')})`
    ).bind(tabel, l, ...rows.map((r) => r.id)).all<{ ref_id: number; field: string; isi: string }>();
    for (const t of trs ?? []) tr.set(`${t.ref_id}:${t.field}`, t.isi);
  }
  const items = rows.map((r) => ({
    id: r.id,
    fields: def.fields.map((f) => ({ field: f, base: r[f] ?? '', text: tr.get(`${r.id}:${f}`) ?? null })),
  }));
  return apiResponse(c, 200, true, 'Success', { total: total?.n ?? 0, page, size, items });
});

type KontenItem = { id: number; field: string; text: string };
cmsTerjemahan.put('/konten/:tabel', async (c) => {
  const tabel = c.req.param('tabel');
  const def = Object.prototype.hasOwnProperty.call(KONTEN, tabel) ? KONTEN[tabel] : null;
  if (!def) return apiResponse(c, 404, false, 'Tabel tidak dikenal');
  const b = await body<{ lang: string; items: KontenItem[] }>(c);
  const l = lang(b?.lang);
  if (!b || !l || !Array.isArray(b.items) || !b.items.length || b.items.length > MAX_BATCH) {
    return apiResponse(c, 400, false, 'Permintaan tidak valid');
  }
  const stmts = [];
  for (const it of b.items) {
    if (!Number.isInteger(it?.id) || !def.fields.includes(it.field) || typeof it.text !== 'string' || it.text.length > MAX_TEXT) {
      return apiResponse(c, 400, false, 'Item tidak valid');
    }
    const text = it.text.trim();
    stmts.push(text
      ? c.env.DB.prepare('INSERT OR REPLACE INTO konten_terjemahan (tabel, ref_id, field, lang, isi) VALUES (?, ?, ?, ?, ?)')
          .bind(tabel, it.id, it.field, l, text)
      : c.env.DB.prepare('DELETE FROM konten_terjemahan WHERE tabel = ? AND ref_id = ? AND field = ? AND lang = ?')
          .bind(tabel, it.id, it.field, l));
  }
  await c.env.DB.batch(stmts);
  return apiResponse(c, 200, true, 'Terjemahan tersimpan', { saved: stmts.length });
});

// ── Kisah (kisah_terjemahan per locale) ──

cmsTerjemahan.get('/kisah', async (c) => {
  const l = lang(c.req.query('lang'));
  if (!l) return apiResponse(c, 400, false, 'Kode bahasa tidak valid');
  const { results } = await c.env.DB.prepare(
    `SELECT k.id, k.slug, k.status,
            b.judul AS base_judul, b.ringkasan AS base_ringkasan, b.isi AS base_isi, b.rujukan AS base_rujukan,
            t.judul, t.ringkasan, t.isi, t.rujukan, (t.kisah_id IS NOT NULL) AS translated
       FROM kisah k
       LEFT JOIN kisah_terjemahan b ON b.kisah_id = k.id AND b.locale = 'id'
       LEFT JOIN kisah_terjemahan t ON t.kisah_id = k.id AND t.locale = ?
      ORDER BY k.id`
  ).bind(l).all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

cmsTerjemahan.put('/kisah/:id/:lang', async (c) => {
  const id = Number(c.req.param('id'));
  const l = lang(c.req.param('lang'));
  const b = await body<{ judul?: string; ringkasan?: string; isi?: string; rujukan?: string }>(c);
  if (!Number.isInteger(id) || !l || !b) return apiResponse(c, 400, false, 'Permintaan tidak valid');
  const f = (v: unknown) => (typeof v === 'string' ? v.trim().slice(0, MAX_TEXT) : '');
  if (!(await c.env.DB.prepare('SELECT 1 AS ok FROM kisah WHERE id = ?').bind(id).first())) {
    return apiResponse(c, 404, false, 'Kisah tidak ditemukan');
  }
  if (!f(b.judul) && !f(b.ringkasan) && !f(b.isi) && !f(b.rujukan)) {
    await c.env.DB.prepare('DELETE FROM kisah_terjemahan WHERE kisah_id = ? AND locale = ?').bind(id, l).run();
    return apiResponse(c, 200, true, 'Terjemahan kisah dihapus');
  }
  if (!f(b.judul)) return apiResponse(c, 400, false, 'Judul wajib diisi');
  await c.env.DB.prepare(
    'INSERT OR REPLACE INTO kisah_terjemahan (kisah_id, locale, judul, ringkasan, isi, rujukan) VALUES (?, ?, ?, ?, ?, ?)'
  ).bind(id, l, f(b.judul), f(b.ringkasan), f(b.isi), f(b.rujukan)).run();
  return apiResponse(c, 200, true, 'Terjemahan kisah tersimpan');
});

export default cmsTerjemahan;
