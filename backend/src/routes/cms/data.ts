import { Hono } from 'hono';
import { Env } from '../../types/env';
import { apiResponse } from '../../helpers/response';
import { dashboardAdminAuth } from '../../middleware/dashboardAdminAuth';

/**
 * CRUD generik untuk semua tabel D1: satu mekanisme yang membaca metadata tabel (sqlite_master + PRAGMA table_info),
 * jadi tabel baru otomatis tercakup. Nama tabel/kolom hanya dipakai setelah dicocokkan dengan metadata itu.
 *
 * Kebijakan:
 *  - disembunyikan: tabel internal dan tabel berisi token perangkat;
 *  - baca-saja: data akun dan progres pengguna (tidak boleh ditambah, diubah, dihapus dari CMS);
 *  - kolom bernama password/token/secret/hash tidak pernah dikirim ke CMS.
 */
const cmsData = new Hono<{ Bindings: Env }>();
cmsData.use('*', dashboardAdminAuth);

export const HIDDEN_TABLES = new Set(['fcm_tokens', 'cms_meta', 'd1_migrations']);
export const READONLY_TABLES = new Set(['users', 'user_progress', 'user_days', 'league_members']);
const SECRET_COL = /pass|token|secret|hash/i;
const isInternal = (t: string) => t.startsWith('sqlite_') || t.startsWith('_cf_') || HIDDEN_TABLES.has(t);

const GROUPS: [string, string[]][] = [
  ["Al-Qur'an", ['surah', 'ayat', 'ayat_en', 'ayat_terjemahan', 'tafsir']],
  ['Hadits', ['had_imam', 'hadits_konten', 'hadits_arbain', 'hadits_bab', 'hadits_koleksi', 'hadits_tema', 'hadits_tema_item', 'hadits_terjemahan', 'hadits_en']],
  ['Doa', ['doa_kategori', 'doa', 'doa_bahasa_kategori', 'doa_bahasa', 'doa_harian']],
  ['Dzikir & Tasbih', ['dzikir', 'dzikir_sesi', 'tasbih_frasa']],
  ['Artikel', ['artikel_kategori', 'artikel']],
  ['Kisah', ['kisah_kategori', 'kisah', 'kisah_terjemahan']],
  ['Mushaf', ['mushaf_pages', 'mushaf_ayah_coordinates']],
  ['Terjemahan umum', ['konten_terjemahan']],
  ['Pengumuman', ['event', 'notifikasi']],
  ['Pengguna (baca-saja)', ['users', 'user_progress', 'user_days', 'league_members']],
];
const groupOf = (t: string) => GROUPS.find(([, ts]) => ts.includes(t))?.[0] ?? 'Lainnya';

type Col = { name: string; type: string; notnull: boolean; pk: number; dflt: string | null };
const q = (id: string) => `"${id.replace(/"/g, '""')}"`;
const MAX_VALUE = 500_000;
const PREVIEW = 240;

async function tableNames(db: D1Database): Promise<string[]> {
  const { results } = await db.prepare("SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name").all<{ name: string }>();
  return (results ?? []).map((r) => r.name).filter((n) => !isInternal(n));
}

async function columns(db: D1Database, table: string): Promise<Col[]> {
  const { results } = await db.prepare(`PRAGMA table_info(${q(table)})`).all<any>();
  return (results ?? []).map((r) => ({
    name: r.name, type: String(r.type || '').toUpperCase(), notnull: !!r.notnull, pk: Number(r.pk) || 0, dflt: r.dflt_value ?? null,
  }));
}

const kindOf = (c: Col): 'int' | 'real' | 'text' => (/INT/.test(c.type) ? 'int' : /REAL|FLOA|DOUB|NUM|DEC/.test(c.type) ? 'real' : 'text');

type Meta = { table: string; cols: Col[]; visible: Col[]; pks: Col[]; readOnly: boolean };
async function meta(c: any, table: string): Promise<Meta | null> {
  const names = await tableNames(c.env.DB);
  if (!names.includes(table)) return null;
  const cols = await columns(c.env.DB, table);
  return { table, cols, visible: cols.filter((x) => !SECRET_COL.test(x.name)), pks: cols.filter((x) => x.pk > 0).sort((a, b) => a.pk - b.pk), readOnly: READONLY_TABLES.has(table) };
}

/** Kunci baris: kolom primary key, atau rowid bila tabel tanpa PK. */
const keyWhere = (m: Meta, key: any): { sql: string; args: unknown[] } | string => {
  if (!key || typeof key !== 'object') return 'Kunci baris diperlukan';
  const parts: string[] = [];
  const args: unknown[] = [];
  if (m.pks.length) {
    for (const p of m.pks) {
      if (key[p.name] === undefined || key[p.name] === null) return `Kunci ${p.name} diperlukan`;
      parts.push(`${q(p.name)} = ?`); args.push(key[p.name]);
    }
  } else {
    if (!Number.isInteger(key._rowid)) return 'Kunci _rowid diperlukan';
    parts.push('rowid = ?'); args.push(key._rowid);
  }
  return { sql: parts.join(' AND '), args };
};

/** Cocokkan nilai dengan tipe kolom; mengembalikan teks galat bila tak valid. */
function coerce(col: Col, v: unknown): { ok: true; v: unknown } | { ok: false; err: string } {
  const kind = kindOf(col);
  if (v === null || v === undefined || (v === '' && kind !== 'text')) {
    return col.notnull && col.dflt === null && col.pk === 0 ? { ok: false, err: `${col.name} wajib diisi` } : { ok: true, v: null };
  }
  if (kind === 'int') {
    const n = typeof v === 'number' ? v : Number(String(v).trim());
    return Number.isInteger(n) ? { ok: true, v: n } : { ok: false, err: `${col.name} harus bilangan bulat` };
  }
  if (kind === 'real') {
    const n = typeof v === 'number' ? v : Number(String(v).trim());
    return Number.isFinite(n) ? { ok: true, v: n } : { ok: false, err: `${col.name} harus angka` };
  }
  if (typeof v !== 'string') return { ok: false, err: `${col.name} harus teks` };
  if (v.length > MAX_VALUE) return { ok: false, err: `${col.name} terlalu panjang` };
  if (v === '' && col.notnull && col.dflt === null && col.pk === 0) return { ok: false, err: `${col.name} wajib diisi` };
  return { ok: true, v };
}

function buildValues(m: Meta, values: any, insert: boolean): { cols: string[]; args: unknown[] } | string {
  if (!values || typeof values !== 'object' || Array.isArray(values)) return 'Nilai tidak valid';
  const cols: string[] = [];
  const args: unknown[] = [];
  for (const col of m.visible) {
    const given = Object.prototype.hasOwnProperty.call(values, col.name);
    if (!given) {
      if (insert && col.notnull && col.dflt === null && !(col.pk > 0 && kindOf(col) === 'int')) return `${col.name} wajib diisi`;
      continue;
    }
    if (insert && col.pk > 0 && kindOf(col) === 'int' && (values[col.name] === '' || values[col.name] === null)) continue; // otomatis
    const r = coerce(col, values[col.name]);
    if (!r.ok) return r.err;
    cols.push(col.name); args.push(r.v);
  }
  for (const k of Object.keys(values)) if (!m.cols.some((c) => c.name === k)) return `Kolom ${k} tidak ada`;
  for (const k of Object.keys(values)) if (SECRET_COL.test(k)) return `Kolom ${k} tidak boleh diubah dari CMS`;
  return { cols, args };
}

const dbError = (e: any) => {
  const msg = String(e?.message ?? e);
  if (/UNIQUE/i.test(msg)) return 'Nilai sudah dipakai (melanggar kolom unik/kunci)';
  if (/FOREIGN KEY/i.test(msg)) return 'Terkait data lain (kunci asing): pastikan data induk ada / tidak lagi dipakai';
  if (/NOT NULL/i.test(msg)) return 'Ada kolom wajib yang kosong';
  if (/CHECK/i.test(msg)) return 'Nilai tidak memenuhi aturan kolom (CHECK)';
  return null;
};

cmsData.get('/tables', async (c) => {
  const names = await tableNames(c.env.DB);
  const counts = new Map<string, number>();
  // D1 membatasi SELECT gabungan, jadi satu COUNT per tabel dalam satu batch.
  const rs = await c.env.DB.batch<{ n: number }>(names.map((n) => c.env.DB.prepare(`SELECT COUNT(*) AS n FROM ${q(n)}`)));
  names.forEach((n, i) => counts.set(n, rs[i]?.results?.[0]?.n ?? 0));
  const gi = (t: string) => { const i = GROUPS.findIndex(([g]) => g === groupOf(t)); return i < 0 ? GROUPS.length : i; };
  names.sort((a, b) => gi(a) - gi(b) || GROUPS.flatMap(([, x]) => x).indexOf(a) - GROUPS.flatMap(([, x]) => x).indexOf(b) || a.localeCompare(b));
  return apiResponse(c, 200, true, 'Success', names.map((t) => ({
    table: t, group: groupOf(t), readOnly: READONLY_TABLES.has(t), rows: counts.get(t) ?? 0,
  })));
});

cmsData.get('/tables/:t/schema', async (c) => {
  const m = await meta(c, c.req.param('t'));
  if (!m) return apiResponse(c, 404, false, 'Tabel tidak ditemukan');
  return apiResponse(c, 200, true, 'Success', {
    table: m.table, readOnly: m.readOnly, hasPk: m.pks.length > 0,
    columns: m.visible.map((x) => ({ name: x.name, type: x.type, kind: kindOf(x), required: x.notnull && x.dflt === null && x.pk === 0, pk: x.pk > 0, auto: x.pk > 0 && kindOf(x) === 'int' && m.pks.length === 1, default: x.dflt })),
  });
});

cmsData.get('/tables/:t/distinct', async (c) => {
  const m = await meta(c, c.req.param('t'));
  const col = m?.visible.find((x) => x.name === c.req.query('col'));
  if (!m || !col) return apiResponse(c, 404, false, 'Kolom tidak ditemukan');
  const { results } = await c.env.DB.prepare(`SELECT DISTINCT ${q(col.name)} AS v FROM ${q(m.table)} WHERE ${q(col.name)} IS NOT NULL ORDER BY 1 LIMIT 100`).all<{ v: unknown }>();
  return apiResponse(c, 200, true, 'Success', (results ?? []).map((r) => r.v));
});

cmsData.get('/tables/:t/rows', async (c) => {
  const m = await meta(c, c.req.param('t'));
  if (!m) return apiResponse(c, 404, false, 'Tabel tidak ditemukan');
  const page = Math.max(1, parseInt(c.req.query('page') || '1', 10) || 1);
  const size = Math.min(100, Math.max(1, parseInt(c.req.query('size') || '25', 10) || 25));
  const where: string[] = [];
  const args: unknown[] = [];
  const search = (c.req.query('q') || '').trim();
  if (search) {
    const textCols = m.visible.filter((x) => kindOf(x) === 'text');
    if (textCols.length) {
      where.push(`(${textCols.map((x) => `${q(x.name)} LIKE ? ESCAPE '\\'`).join(' OR ')})`);
      const like = `%${search.replace(/[\\%_]/g, '\\$&')}%`;
      for (const _ of textCols) args.push(like);
    }
  }
  for (const [k, v] of Object.entries(c.req.queries())) {
    if (!k.startsWith('f.')) continue;
    const col = m.visible.find((x) => x.name === k.slice(2));
    if (!col) return apiResponse(c, 400, false, `Kolom filter ${k.slice(2)} tidak ada`);
    const val = v[0] ?? '';
    if (val === '') continue;
    const r = kindOf(col) === 'text' ? { ok: true as const, v: val } : coerce(col, val);
    if (!r.ok) return apiResponse(c, 400, false, r.err);
    where.push(`${q(col.name)} = ?`); args.push(r.v);
  }
  const sortCol = m.visible.find((x) => x.name === c.req.query('sort'));
  const order = c.req.query('order') === 'desc' ? 'DESC' : 'ASC';
  const orderBy = sortCol ? `${q(sortCol.name)} ${order}` : m.pks.length ? m.pks.map((p) => q(p.name)).join(', ') : 'rowid';
  const sel = m.visible.map((x) => kindOf(x) === 'text' ? `substr(${q(x.name)}, 1, ${PREVIEW + 1}) AS ${q(x.name)}, length(${q(x.name)}) AS ${q('__len_' + x.name)}` : q(x.name));
  const w = where.length ? `WHERE ${where.join(' AND ')}` : '';
  const total = await c.env.DB.prepare(`SELECT COUNT(*) AS n FROM ${q(m.table)} ${w}`).bind(...args).first<{ n: number }>();
  const { results } = await c.env.DB.prepare(
    `SELECT ${m.pks.length ? '' : 'rowid AS _rowid, '}${sel.join(', ')} FROM ${q(m.table)} ${w} ORDER BY ${orderBy} LIMIT ? OFFSET ?`
  ).bind(...args, size, (page - 1) * size).all<Record<string, any>>();
  const items = (results ?? []).map((r) => {
    const out: Record<string, any> = {};
    const truncated: string[] = [];
    for (const [k, v] of Object.entries(r)) {
      if (k.startsWith('__len_')) { if (Number(v) > PREVIEW) truncated.push(k.slice(6)); continue; }
      out[k] = v;
    }
    for (const k of truncated) out[k] = String(out[k]).slice(0, PREVIEW) + '…';
    return { row: out, truncated };
  });
  return apiResponse(c, 200, true, 'Success', { total: total?.n ?? 0, page, size, items });
});

/** Satu baris lengkap (tanpa pemotongan teks) untuk form edit. */
cmsData.post('/tables/:t/row', async (c) => {
  const m = await meta(c, c.req.param('t'));
  if (!m) return apiResponse(c, 404, false, 'Tabel tidak ditemukan');
  const b: any = await c.req.json().catch(() => null);
  const w = keyWhere(m, b?.key);
  if (typeof w === 'string') return apiResponse(c, 400, false, w);
  const row = await c.env.DB.prepare(`SELECT ${m.visible.map((x) => q(x.name)).join(', ')} FROM ${q(m.table)} WHERE ${w.sql}`).bind(...w.args).first();
  return row ? apiResponse(c, 200, true, 'Success', row) : apiResponse(c, 404, false, 'Baris tidak ditemukan');
});

const writable = async (c: any) => {
  const m = await meta(c, c.req.param('t'));
  if (!m) return { err: apiResponse(c, 404, false, 'Tabel tidak ditemukan') };
  if (m.readOnly) return { err: apiResponse(c, 403, false, 'Tabel ini baca-saja di CMS') };
  return { m };
};

cmsData.post('/tables/:t/rows', async (c) => {
  const { m, err } = await writable(c);
  if (err || !m) return err!;
  const b: any = await c.req.json().catch(() => null);
  const v = buildValues(m, b?.values, true);
  if (typeof v === 'string') return apiResponse(c, 400, false, v);
  try {
    const sql = v.cols.length
      ? `INSERT INTO ${q(m.table)} (${v.cols.map(q).join(', ')}) VALUES (${v.cols.map(() => '?').join(', ')})`
      : `INSERT INTO ${q(m.table)} DEFAULT VALUES`;
    const r = await c.env.DB.prepare(sql).bind(...v.args).run();
    return apiResponse(c, 201, true, 'Baris ditambahkan', { id: r.meta?.last_row_id ?? null });
  } catch (e) {
    const t = dbError(e);
    if (t) return apiResponse(c, 400, false, t);
    throw e;
  }
});

cmsData.put('/tables/:t/rows', async (c) => {
  const { m, err } = await writable(c);
  if (err || !m) return err!;
  const b: any = await c.req.json().catch(() => null);
  const w = keyWhere(m, b?.key);
  if (typeof w === 'string') return apiResponse(c, 400, false, w);
  const v = buildValues(m, b?.values, false);
  if (typeof v === 'string') return apiResponse(c, 400, false, v);
  if (!v.cols.length) return apiResponse(c, 400, false, 'Tidak ada yang diubah');
  try {
    const r = await c.env.DB.prepare(`UPDATE ${q(m.table)} SET ${v.cols.map((x) => `${q(x)} = ?`).join(', ')} WHERE ${w.sql}`).bind(...v.args, ...w.args).run();
    if (!r.meta?.changes) return apiResponse(c, 404, false, 'Baris tidak ditemukan');
    return apiResponse(c, 200, true, 'Baris disimpan');
  } catch (e) {
    const t = dbError(e);
    if (t) return apiResponse(c, 400, false, t);
    throw e;
  }
});

cmsData.delete('/tables/:t/rows', async (c) => {
  const { m, err } = await writable(c);
  if (err || !m) return err!;
  const b: any = await c.req.json().catch(() => null);
  const w = keyWhere(m, b?.key);
  if (typeof w === 'string') return apiResponse(c, 400, false, w);
  try {
    const r = await c.env.DB.prepare(`DELETE FROM ${q(m.table)} WHERE ${w.sql}`).bind(...w.args).run();
    if (!r.meta?.changes) return apiResponse(c, 404, false, 'Baris tidak ditemukan');
    return apiResponse(c, 200, true, 'Baris dihapus');
  } catch (e) {
    const t = dbError(e);
    if (t) return apiResponse(c, 400, false, t);
    throw e;
  }
});

export default cmsData;
