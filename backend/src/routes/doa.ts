import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { overlayTerjemahan, reqLang } from '../helpers/translate';

const doa = new Hono<{ Bindings: Env }>();

function extractArabicFromHtml(html: string): string {
  if (!html) return '';
  const matches = html.match(/<p class=['"]arabic['"]>([\s\S]*?)<\/p>/gi);
  if (matches && matches.length > 0) {
    return matches
      .map((m) => m.replace(/<[^>]+>/g, ' ').replace(/&nbsp;/g, ' ').replace(/\s+/g, ' ').trim())
      .filter(Boolean)
      .join('\n\n');
  }
  return '';
}

function extractLatinFromHtml(html: string): string {
  if (!html) return '';
  const matches = html.match(/<p class=['"]latin-text['"]>([\s\S]*?)<\/p>/gi);
  if (matches && matches.length > 0) {
    return matches
      .map((m) => m.replace(/<[^>]+>/g, ' ').replace(/&nbsp;/g, ' ').replace(/\s+/g, ' ').trim())
      .filter(Boolean)
      .join('\n\n');
  }
  return '';
}

// Kolom doa yang bisa diterjemahkan (konten_terjemahan, tabel 'doa').
const DOA_FIELDS = { judul: ['judul'], terjemahan: ['terjemahan'] };

function formatDoaRow(row: any) {
  let arabic = (row.teks_arab || '').trim();
  if (!arabic && row.terjemahan) {
    arabic = extractArabicFromHtml(row.terjemahan);
  }
  let latin = (row.teks_latin || '').trim();
  if (!latin && row.terjemahan) {
    latin = extractLatinFromHtml(row.terjemahan);
  }

  const terjemahan = row.terjemahan || '';
  return {
    ...row,
    teks_arab: arabic,
    teks_latin: latin,
    terjemahan: terjemahan,
    arab: arabic,
    arabic: arabic,
    latin: latin,
    transliteration: latin,
    arti: terjemahan,
    translations: terjemahan,
    isi: terjemahan,
  };
}

/**
 * Bahasa dengan konten doa sendiri (doa_bahasa*): kode bahasa bila ?lang punya kategori di
 * doa_bahasa_kategori, selain itu null (pakai tabel Indonesia + konten_terjemahan).
 */
async function standaloneLang(c: any): Promise<string | null> {
  const lang = reqLang(c);
  if (!lang) return null;
  const row = await c.env.DB.prepare('SELECT 1 AS ok FROM doa_bahasa_kategori WHERE lang = ? LIMIT 1').bind(lang).first();
  return row ? lang : null;
}

const withLang = (rows: any[], lang: string) => rows.map((r) => formatDoaRow({ ...r, bahasa: lang }));

// GET /api/v1/doa/bahasa — bahasa yang punya konten doa sendiri + jumlahnya
doa.get('/bahasa', async (c) => {
  try {
    const { results } = await c.env.DB.prepare(
      `SELECT k.lang, COUNT(DISTINCT k.id) AS kategori, (SELECT COUNT(*) FROM doa_bahasa d WHERE d.lang = k.lang) AS doa
         FROM doa_bahasa_kategori k GROUP BY k.lang ORDER BY k.lang`
    ).all();
    return apiResponse(c, 200, true, 'Success', results || []);
  } catch (e: any) {
    return apiResponse(c, 500, false, e.message, []);
  }
});

// GET /api/v1/doa?page=1&limit=20
doa.get('/', async (c) => {
  const page = Math.max(1, parseInt(c.req.query('page') || '1', 10));
  const limit = Math.min(50, Math.max(1, parseInt(c.req.query('limit') || '20', 10)));
  const offset = (page - 1) * limit;

  try {
    const own = await standaloneLang(c);
    if (own) {
      const t: any = await c.env.DB.prepare('SELECT COUNT(*) AS total FROM doa_bahasa WHERE lang = ?').bind(own).first();
      const { results } = await c.env.DB.prepare('SELECT * FROM doa_bahasa WHERE lang = ? ORDER BY id ASC LIMIT ? OFFSET ?').bind(own, limit, offset).all();
      const total = t?.total || 0;
      return apiResponse(c, 200, true, 'Success', withLang(results || [], own), { page, limit, total, totalPages: Math.ceil(total / limit) });
    }
    const countRes: any = await c.env.DB.prepare('SELECT COUNT(*) as total FROM doa').first();
    const total = countRes?.total || 0;

    const { results } = await c.env.DB.prepare(
      'SELECT * FROM doa ORDER BY id ASC LIMIT ? OFFSET ?'
    ).bind(limit, offset).all();

    const formatted = (await overlayTerjemahan(c, 'doa', results || [], DOA_FIELDS)).map(formatDoaRow);

    return apiResponse(c, 200, true, 'Success', formatted, {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    });
  } catch (e: any) {
    return apiResponse(c, 200, true, 'Success', []);
  }
});

// GET /api/v1/doa/category
doa.get('/category', async (c) => {
  try {
    const own = await standaloneLang(c);
    if (own) {
      const { results } = await c.env.DB.prepare('SELECT id, nama, icon FROM doa_bahasa_kategori WHERE lang = ? ORDER BY urutan ASC, id ASC').bind(own).all();
      return apiResponse(c, 200, true, 'Success', (results || []).map((r: any) => ({ ...r, bahasa: own })));
    }
    const { results } = await c.env.DB.prepare('SELECT * FROM doa_kategori ORDER BY id ASC').all();
    return apiResponse(c, 200, true, 'Success', await overlayTerjemahan(c, 'doa_kategori', results || [], { nama: ['nama'] }));
  } catch (e: any) {
    return apiResponse(c, 200, true, 'Success', []);
  }
});

// GET /api/v1/doa/category/:id
doa.get('/category/:id', async (c) => {
  const id = c.req.param('id');
  try {
    // ID kategori bahasa sendiri unik lintas bahasa, jadi cukup dicari langsung
    const own: any = await c.env.DB.prepare('SELECT id, nama, icon, lang AS bahasa FROM doa_bahasa_kategori WHERE id = ?').bind(id).first();
    if (own) return apiResponse(c, 200, true, 'Success', own);
    const item: any = await c.env.DB.prepare('SELECT * FROM doa_kategori WHERE id = ?').bind(id).first();
    if (item) await overlayTerjemahan(c, 'doa_kategori', [item], { nama: ['nama'] });
    if (!item) return apiResponse(c, 404, false, 'Kategori tidak ditemukan', null);
    return apiResponse(c, 200, true, 'Success', item);
  } catch (e: any) {
    return apiResponse(c, 404, false, 'Kategori tidak ditemukan', null);
  }
});

// GET /api/v1/doa/list/:id?page=1&limit=15&search= (by category)
doa.get('/list/:id', async (c) => {
  const categoryId = c.req.param('id');
  const search = c.req.query('search') || '';
  const page = Math.max(1, parseInt(c.req.query('page') || '1', 10));
  const limit = Math.min(50, Math.max(1, parseInt(c.req.query('limit') || '15', 10)));
  const offset = (page - 1) * limit;

  try {
    const ownCat: any = await c.env.DB.prepare('SELECT lang FROM doa_bahasa_kategori WHERE id = ?').bind(categoryId).first();
    if (ownCat) {
      const like = search ? ' AND (judul LIKE ? OR terjemahan LIKE ?)' : '';
      const sp = search ? [`%${search}%`, `%${search}%`] : [];
      const t: any = await c.env.DB.prepare(`SELECT COUNT(*) AS total FROM doa_bahasa WHERE kategori_id = ?${like}`).bind(categoryId, ...sp).first();
      const { results } = await c.env.DB.prepare(`SELECT * FROM doa_bahasa WHERE kategori_id = ?${like} ORDER BY urutan ASC, id ASC LIMIT ? OFFSET ?`).bind(categoryId, ...sp, limit, offset).all();
      const total = t?.total || 0;
      return apiResponse(c, 200, true, 'Success', withLang(results || [], ownCat.lang), { page, limit, total, totalPages: Math.ceil(total / limit) });
    }
    let countSql = 'SELECT COUNT(*) as total FROM doa WHERE kategori_id = ?';
    let dataSql = 'SELECT * FROM doa WHERE kategori_id = ?';
    const params: any[] = [categoryId];

    if (search) {
      countSql += ' AND (judul LIKE ? OR terjemahan LIKE ?)';
      dataSql += ' AND (judul LIKE ? OR terjemahan LIKE ?)';
      params.push(`%${search}%`, `%${search}%`);
    }

    const countRes: any = await c.env.DB.prepare(countSql).bind(...params).first();
    const total = countRes?.total || 0;

    dataSql += ' ORDER BY id ASC LIMIT ? OFFSET ?';
    const { results } = await c.env.DB.prepare(dataSql).bind(...params, limit, offset).all();

    const formatted = (await overlayTerjemahan(c, 'doa', results || [], DOA_FIELDS)).map(formatDoaRow);

    return apiResponse(c, 200, true, 'Success', formatted, {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    });
  } catch (e: any) {
    return apiResponse(c, 200, true, 'Success', []);
  }
});

// GET /api/v1/doa/detail/:id
doa.get('/detail/:id', async (c) => {
  const id = c.req.param('id');
  try {
    const own: any = await c.env.DB.prepare('SELECT * FROM doa_bahasa WHERE id = ?').bind(id).first();
    if (own) return apiResponse(c, 200, true, 'Success', formatDoaRow({ ...own, bahasa: own.lang }));
    const item: any = await c.env.DB.prepare('SELECT * FROM doa WHERE id = ?').bind(id).first();
    if (!item) return apiResponse(c, 404, false, 'Doa tidak ditemukan', null);
    await overlayTerjemahan(c, 'doa', [item], DOA_FIELDS);
    return apiResponse(c, 200, true, 'Success', formatDoaRow(item));
  } catch (e: any) {
    return apiResponse(c, 404, false, 'Doa tidak ditemukan', null);
  }
});

// GET /api/v1/doa/harian?lang= — doa harian pendek untuk layar Doa Harian
doa.get('/harian', async (c) => {
  try {
    const { results } = await c.env.DB.prepare(
      'SELECT id, slug, kategori, icon, tone, urutan, judul, arab, latin, arti, sumber FROM doa_harian ORDER BY urutan ASC'
    ).all();
    return apiResponse(c, 200, true, 'Success', await overlayTerjemahan(c, 'doa_harian', results || [],
      { judul: ['judul'], arti: ['arti'], sumber: ['sumber'] }));
  } catch (e: any) {
    return apiResponse(c, 500, false, e.message, []);
  }
});

// GET /api/v1/doa/dzikir-sesi?waktu=pagi|petang&lang= — dzikir pagi/petang untuk layar sesi
doa.get('/dzikir-sesi', async (c) => {
  const waktu = c.req.query('waktu');
  try {
    const { results } = await (waktu
      ? c.env.DB.prepare('SELECT * FROM dzikir_sesi WHERE waktu = ? ORDER BY urutan ASC').bind(waktu)
      : c.env.DB.prepare('SELECT * FROM dzikir_sesi ORDER BY waktu DESC, urutan ASC')).all();
    return apiResponse(c, 200, true, 'Success', await overlayTerjemahan(c, 'dzikir_sesi', results || [],
      { judul: ['judul'], transliterasi: ['transliterasi'], arti: ['arti'], faedah: ['faedah'] }));
  } catch (e: any) {
    return apiResponse(c, 500, false, e.message, []);
  }
});

// GET /api/v1/doa/tasbih?lang= — frasa tasbih
doa.get('/tasbih', async (c) => {
  try {
    const { results } = await c.env.DB.prepare('SELECT id, urutan, label, arab, arti FROM tasbih_frasa ORDER BY urutan ASC').all();
    return apiResponse(c, 200, true, 'Success', await overlayTerjemahan(c, 'tasbih_frasa', results || [], { arti: ['arti'] }));
  } catch (e: any) {
    return apiResponse(c, 500, false, e.message, []);
  }
});

// GET /api/v1/doa/dzikir
doa.get('/dzikir', async (c) => {
  try {
    const { results } = await c.env.DB.prepare('SELECT * FROM dzikir ORDER BY id ASC').all();
    return apiResponse(c, 200, true, 'Success', await overlayTerjemahan(c, 'dzikir', results || [], { judul: ['judul'], terjemahan: ['terjemahan'] }));
  } catch (e: any) {
    return apiResponse(c, 200, true, 'Success', []);
  }
});

export default doa;
