import { Context, Hono, Next } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { ensureSurahTafsir, TAFSIR_SOURCES } from '../helpers/tafsir';
import {
  ayahAudioUrl,
  intIn,
  JUZ_START_PAGES_MADINAH,
  JUZ_STARTS,
  juzOf,
  likePattern,
  searchKey,
} from '../helpers/quran';

import { cacheEpoch } from '../helpers/cache';

const quran = new Hono<{ Bindings: Env }>();

// Teks Al-Qur'an tidak berubah di antara impor: simpan di cache edge sehari.
const CACHE_CONTROL = 'public, max-age=300, s-maxage=86400';

/** Cache edge (Cache API) untuk GET yang berhasil. Tanpa Cache API (tes) langsung lewat. */
const edgeCache = async (c: Context<{ Bindings: Env }>, next: Next) => {
  const cache: Cache | undefined = (globalThis as any).caches?.default;
  if (!cache || c.req.method !== 'GET') return next();
  const u = new URL(c.req.url);
  u.searchParams.set('__v', String(await cacheEpoch(c.env.DB))); // versi dari CMS: edit langsung menembus cache
  const key = new Request(u.toString(), { method: 'GET' });
  const hit = await cache.match(key);
  // Salinan dengan header yang bisa diubah (CORS ditambahkan sesudahnya).
  if (hit) return new Response(hit.body, hit);
  await next();
  if (c.res.status === 200 && c.res.headers.get('Cache-Control') === CACHE_CONTROL) {
    const put = cache.put(key, c.res.clone());
    try {
      c.executionCtx.waitUntil(put);
    } catch {
      await put;
    }
  }
};
quran.use('*', edgeCache);

type SurahRow = { id: number; nama: string; asma: string; jumlah_ayat: number; tipe: string; arti: string | null; audio_url: string | null };

/** 114 surah, dibaca sekali per isolate (data statis). */
let surahCache: SurahRow[] | null = null;
let surahEpoch = 0;
const allSurah = async (db: D1Database): Promise<SurahRow[]> => {
  const epoch = await cacheEpoch(db);
  if (surahCache && surahEpoch === epoch) return surahCache;
  const { results } = await db
    .prepare('SELECT id, nama, asma, jumlah_ayat, tipe, arti, audio_url FROM surah ORDER BY id')
    .all<SurahRow>();
  const rows = results ?? [];
  if (rows.length === 114) { surahCache = rows; surahEpoch = epoch; }
  return rows;
};
/** Untuk tes: kosongkan cache isolate. */
export const resetQuranCache = () => {
  surahCache = null;
};

/** Urutan global ayat pertama tiap surah (Al-Fatihah:1 = 1). */
const firstGlobalIndex = (surahs: SurahRow[], id: number) =>
  surahs.filter((s) => s.id < id).reduce((n, s) => n + s.jumlah_ayat, 0) + 1;

const surahListItem = (s: SurahRow) => ({
  id: s.id,
  nama: s.nama,
  asma: s.asma,
  arab: s.asma,
  ayat: s.jumlah_ayat,
  tipe: s.tipe,
  type: s.tipe,
  arti: s.arti ?? '',
});

const fail = (c: Context, where: string, e: unknown) => {
  console.error(`quran/${where} failed`, e);
  return apiResponse(c, 500, false, "Gagal memuat data Al-Qur'an", null);
};

// GET /api/v1/quran/tajwid/hukum?lang= — hukum tajwid aktif: warna terang/gelap + judul/deskripsi (bahasa; id bila tak ada).
// Diedit lewat CMS (/cms/tajwid), jadi warna dan legenda berubah tanpa update aplikasi.
quran.get('/tajwid/hukum', async (c) => {
  try {
    const en = (c.req.query('lang') ?? '').toLowerCase().startsWith('en');
    const { results } = await c.env.DB.prepare('SELECT * FROM tajwid_hukum WHERE aktif = 1 ORDER BY urut').all<any>();
    const data = (results ?? []).map((h) => ({
      kode: h.kode,
      urut: h.urut,
      warna_terang: h.warna_terang,
      warna_gelap: h.warna_gelap,
      judul: en ? h.judul_en : h.judul_id,
      deskripsi: en ? h.deskripsi_en : h.deskripsi_id,
    }));
    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(c, 200, true, 'Success', data);
  } catch (e) {
    return fail(c, 'tajwid/hukum', e);
  }
});

// GET /api/v1/quran/tajwid/surah/:id — anotasi tajwid per ayat: "mulai,akhir,urut;..." (indeks UTF-16 pada teks_arab;
// `panjang` dipakai app untuk memastikan teks yang sama). Ayat tanpa baris = app memakai mesin lokal.
quran.get('/tajwid/surah/:id', async (c) => {
  try {
    const id = intIn(c.req.param('id'), 1, 114);
    if (!id) return apiResponse(c, 400, false, 'Surah tidak valid');
    const { results } = await c.env.DB.prepare(
      'SELECT nomor_ayat AS ayah, panjang, anotasi FROM tajwid_ayat WHERE surah_id = ? ORDER BY nomor_ayat'
    ).bind(id).all();
    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(c, 200, true, 'Success', { surah: id, ayat: results ?? [] });
  } catch (e) {
    return fail(c, 'tajwid/surah', e);
  }
});

// GET /api/v1/quran/surah?search= — daftar surah; cari nama latin (toleran ejaan:
// "al baqarah", "yaa siin") atau arti ("sapi").
quran.get('/surah', async (c) => {
  try {
    const surahs = await allSurah(c.env.DB);
    const raw = (c.req.query('search') ?? '').trim();
    const key = searchKey(raw);
    const lower = raw.toLowerCase();
    const list = raw
      ? surahs.filter(
          (s) =>
            String(s.id) === raw ||
            (key && searchKey(s.nama).includes(key)) ||
            (key && searchKey(s.nama.replace(/^(al|an|ar|as|asy|at|az|ad)[-\s']/i, '')).startsWith(key)) ||
            (s.arti ?? '').toLowerCase().includes(lower)
        )
      : surahs;
    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(c, 200, true, 'Success', list.map(surahListItem));
  } catch (e) {
    return fail(c, 'surah', e);
  }
});

// ?lang=xx (en, zh, ja, ...) memakai tabel ayat_terjemahan; ayat tanpa baris bahasa itu jatuh ke Indonesia.
type Q = { req: { query: (k: string) => string | undefined } };
const langOf = (c: Q): string | null => {
  const l = (c.req.query('lang') || '').toLowerCase();
  return /^[a-z]{2,3}(-[a-z0-9]{2,8})?$/.test(l) && l !== 'id' ? l : null; // tervalidasi: aman disisipkan ke SQL
};
const ayatTable = (c: Q) => {
  const l = langOf(c);
  return l
    ? `(SELECT a.id, a.surah_id, a.nomor_ayat, a.teks_arab, a.teks_latin, COALESCE(e.terjemahan, a.terjemahan) AS terjemahan, a.audio_url
          FROM ayat a LEFT JOIN ayat_terjemahan e ON e.surah_id = a.surah_id AND e.nomor_ayat = a.nomor_ayat AND e.lang = '${l}')`
    : 'ayat';
};

type AyatRow = { ayat: number; arab: string; latin: string | null; terjemahan: string; audio_url: string | null };

// GET /api/v1/quran/surah/:id — meta surah + semua ayat.
// Bentuk respons dipertahankan untuk app (list/verses, name.*, text.*, translation.*).
quran.get('/surah/:id', async (c) => {
  const id = intIn(c.req.param('id'), 1, 114);
  if (!id) return apiResponse(c, 404, false, 'Surah tidak ditemukan', null);
  try {
    const surahs = await allSurah(c.env.DB);
    const surah = surahs.find((s) => s.id === id);
    if (!surah) return apiResponse(c, 404, false, 'Surah tidak ditemukan', null);
    const { results } = await c.env.DB.prepare(
      `SELECT nomor_ayat AS ayat, teks_arab AS arab, teks_latin AS latin, terjemahan, audio_url
         FROM ${ayatTable(c)} WHERE surah_id = ? ORDER BY nomor_ayat`
    )
      .bind(id)
      .all<AyatRow>();
    const ayats = results ?? [];
    if (ayats.length === 0) return apiResponse(c, 404, false, 'Ayat surah ini belum tersedia', null);

    const base = firstGlobalIndex(surahs, id);
    const verses = ayats.map((a) => {
      const audio = a.audio_url || ayahAudioUrl(id, a.ayat);
      const latin = a.latin ?? '';
      return {
        surat: id,
        ayat: a.ayat,
        juz: juzOf(id, a.ayat),
        arab: a.arab,
        latin_karakter: latin,
        arti: { text: a.terjemahan },
        audio: { 'ar.alafasy': audio, primary: audio },
        number: { inSurah: a.ayat, inQuran: base + a.ayat - 1 },
        text: { arab: a.arab, transliteration: { en: latin, id: latin } },
        translation: { [langOf(c) ?? 'id']: a.terjemahan },
      };
    });

    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(c, 200, true, 'Success', {
      ...surah,
      arti: surah.arti ?? '',
      numberOfVerses: surah.jumlah_ayat,
      name: {
        short: surah.asma,
        transliteration: { id: surah.nama, en: surah.nama },
        translation: { id: surah.arti ?? '' },
      },
      prev: id > 1 ? surahListItem(surahs[id - 2] ?? surah) : null,
      next: id < 114 ? surahListItem(surahs[id] ?? surah) : null,
      list: verses,
      verses,
    });
  } catch (e) {
    return fail(c, 'surah/:id', e);
  }
});

// GET /api/v1/quran/surah/:id/:ayah — satu ayat.
quran.get('/surah/:id/:ayah', async (c) => {
  const id = intIn(c.req.param('id'), 1, 114);
  const ayah = intIn(c.req.param('ayah'), 1, 286);
  if (!id || !ayah) return apiResponse(c, 404, false, 'Ayat tidak ditemukan', null);
  try {
    const a = await c.env.DB.prepare(
      `SELECT nomor_ayat AS ayat, teks_arab AS arab, teks_latin AS latin, terjemahan, audio_url
         FROM ${ayatTable(c)} WHERE surah_id = ? AND nomor_ayat = ?`
    )
      .bind(id, ayah)
      .first<AyatRow>();
    if (!a) return apiResponse(c, 404, false, 'Ayat tidak ditemukan', null);
    const audio = a.audio_url || ayahAudioUrl(id, ayah);
    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(c, 200, true, 'Success', {
      surat: id,
      ayat: ayah,
      juz: juzOf(id, ayah),
      arab: a.arab,
      latin_karakter: a.latin ?? '',
      terjemahan: a.terjemahan,
      arti: { text: a.terjemahan },
      audio_url: audio,
      audio: { 'ar.alafasy': audio, primary: audio },
    });
  } catch (e) {
    return fail(c, 'surah/:id/:ayah', e);
  }
});

const SEARCH_MIN = 3;
const SEARCH_MAX_LIMIT = 50;

// GET /api/v1/quran/search?q=&surah=&page=&limit= — cari ayat di terjemahan dan latin.
// "2:255" atau "2 255" langsung ke ayat itu.
quran.get('/search', async (c) => {
  const q = (c.req.query('q') ?? '').trim().slice(0, 100);
  const page = intIn(c.req.query('page') ?? '1', 1, 1000) ?? 1;
  const limit = intIn(c.req.query('limit') ?? '20', 1, SEARCH_MAX_LIMIT) ?? 20;
  const surahParam = c.req.query('surah');
  const surah = surahParam ? intIn(surahParam, 1, 114) : null;
  if (surahParam && !surah) return apiResponse(c, 422, false, 'Nomor surah tidak valid', null);

  const ref = /^(\d{1,3})\s*[:\s.]\s*(\d{1,3})$/.exec(q);
  try {
    const surahs = await allSurah(c.env.DB);
    const names = new Map(surahs.map((s) => [s.id, s.nama]));
    let where: string;
    let binds: unknown[];
    if (ref) {
      where = 'surah_id = ? AND nomor_ayat = ?';
      binds = [Number(ref[1]), Number(ref[2])];
    } else {
      if (q.length < SEARCH_MIN) {
        return apiResponse(c, 200, true, 'Kata kunci minimal 3 huruf', [], { page, limit, total: 0, totalPages: 0 });
      }
      const p = likePattern(q);
      where = "(terjemahan LIKE ? ESCAPE '\\' OR teks_latin LIKE ? ESCAPE '\\')";
      binds = [p, p];
      if (surah) {
        where += ' AND surah_id = ?';
        binds.push(surah);
      }
    }
    const total =
      (await c.env.DB.prepare(`SELECT COUNT(*) AS n FROM ${ayatTable(c)} WHERE ${where}`).bind(...binds).first<{ n: number }>())?.n ?? 0;
    const { results } = await c.env.DB.prepare(
      `SELECT surah_id AS surat, nomor_ayat AS ayat, teks_arab AS arab, teks_latin AS latin, terjemahan
         FROM ${ayatTable(c)} WHERE ${where} ORDER BY surah_id, nomor_ayat LIMIT ? OFFSET ?`
    )
      .bind(...binds, limit, (page - 1) * limit)
      .all<{ surat: number; ayat: number; arab: string; latin: string | null; terjemahan: string }>();
    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(
      c,
      200,
      true,
      'Success',
      (results ?? []).map((r) => ({
        surat: r.surat,
        nama_surat: names.get(r.surat) ?? '',
        ayat: r.ayat,
        juz: juzOf(r.surat, r.ayat),
        arab: r.arab,
        latin: r.latin ?? '',
        terjemahan: r.terjemahan,
      })),
      { page, limit, total, totalPages: Math.ceil(total / limit) }
    );
  } catch (e) {
    return fail(c, 'search', e);
  }
});

// GET /api/v1/quran/tafsir/:surah/:ayah — Tafsir Kemenag satu ayat.
quran.get('/tafsir/:surah/:ayah', async (c) => {
  const surah = intIn(c.req.param('surah'), 1, 114);
  const ayah = intIn(c.req.param('ayah'), 1, 286);
  if (!surah || !ayah) return apiResponse(c, 422, false, 'Nomor surah/ayat tidak valid', null);
  try {
    const meta = (await allSurah(c.env.DB)).find((s) => s.id === surah);
    if (!meta || ayah > meta.jumlah_ayat) return apiResponse(c, 404, false, 'Ayat tidak ditemukan', null);
    await ensureSurahTafsir(c.env.DB, surah, meta.jumlah_ayat);
    const row = await c.env.DB.prepare("SELECT text FROM tafsir WHERE surah = ? AND ayah = ? AND source = 'kemenag'")
      .bind(surah, ayah)
      .first<{ text: string }>();
    if (!row) return apiResponse(c, 404, false, 'Tafsir ayat ini belum tersedia', null);
    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(c, 200, true, 'Success', {
      surah,
      ayah,
      tafsir: [{ source: 'kemenag', ...TAFSIR_SOURCES.kemenag, text: row.text }],
    });
  } catch (e) {
    console.error('quran/tafsir failed', e);
    return apiResponse(c, 502, false, 'Gagal memuat tafsir', null);
  }
});

// GET /api/v1/quran/random-surah — satu ayat acak (tidak di-cache).
quran.get('/random-surah', async (c) => {
  try {
    const row = await c.env.DB.prepare(
      `SELECT s.nama AS surat, a.surah_id AS surah, a.nomor_ayat, a.teks_arab AS arab, a.terjemahan AS indonesia
         FROM ayat a JOIN surah s ON s.id = a.surah_id
        WHERE a.id >= (SELECT MIN(id) FROM ayat) + ABS(RANDOM()) % (SELECT MAX(id) - MIN(id) + 1 FROM ayat)
        ORDER BY a.id LIMIT 1`
    ).first();
    if (!row) return apiResponse(c, 404, false, 'Ayat belum tersedia', null);
    c.header('Cache-Control', 'no-store');
    return apiResponse(c, 200, true, 'Success', row);
  } catch (e) {
    return fail(c, 'random', e);
  }
});

const juzInfo = (juz: number, surahs: SurahRow[]) => {
  const [startSurah, startAyat] = JUZ_STARTS[juz - 1];
  let endSurah = 114;
  let endAyat = surahs.find((s) => s.id === 114)?.jumlah_ayat ?? 6;
  if (juz < 30) {
    const [ns, na] = JUZ_STARTS[juz];
    endSurah = na > 1 ? ns : ns - 1;
    endAyat = na > 1 ? na - 1 : surahs.find((s) => s.id === endSurah)?.jumlah_ayat ?? 0;
  }
  const name = (id: number) => surahs.find((s) => s.id === id)?.nama ?? '';
  return {
    id: juz,
    juz,
    start: { surah: startSurah, ayat: startAyat, nama: name(startSurah) },
    end: { surah: endSurah, ayat: endAyat, nama: name(endSurah) },
    // Halaman awal di mushaf Madinah 604 halaman (field lama).
    hal: JUZ_START_PAGES_MADINAH[juz - 1],
    surat: name(startSurah),
  };
};

// GET /api/v1/quran/juz — 30 juz dengan awal dan akhirnya.
quran.get('/juz', async (c) => {
  try {
    const surahs = await allSurah(c.env.DB);
    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(c, 200, true, 'Success', Array.from({ length: 30 }, (_, i) => juzInfo(i + 1, surahs)));
  } catch (e) {
    return fail(c, 'juz', e);
  }
});

// GET /api/v1/quran/juz/:juz
quran.get('/juz/:juz', async (c) => {
  const juz = intIn(c.req.param('juz'), 1, 30);
  if (!juz) return apiResponse(c, 404, false, 'Juz tidak ditemukan', null);
  try {
    const surahs = await allSurah(c.env.DB);
    c.header('Cache-Control', CACHE_CONTROL);
    return apiResponse(c, 200, true, 'Success', juzInfo(juz, surahs));
  } catch (e) {
    return fail(c, 'juz/:juz', e);
  }
});

export default quran;
