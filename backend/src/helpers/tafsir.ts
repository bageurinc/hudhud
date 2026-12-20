// Tafsir Kemenag RI (Tahlili), sumber JSON per surah dari proyek quran-json
// (https://github.com/rioastamal/quran-json, data dari quran.kemenag.go.id).
// Dipatok ke satu commit agar isi tidak berubah diam-diam.
const SOURCE_COMMIT = '73b1d5262f30695f5d17d9a61ce6b6af9b74aeda';
const SOURCE_URL = (surah: number) =>
  `https://raw.githubusercontent.com/rioastamal/quran-json/${SOURCE_COMMIT}/surah/${surah}.json`;

export const TAFSIR_SOURCES = {
  kemenag: { name: 'Tafsir Kemenag', kind: 'Tahlili', publisher: 'Kementerian Agama RI' },
} as const;

/** Ambil tafsir satu surah dari sumber: daftar { ayah, text }. */
export const fetchSurahTafsir = async (surah: number) => {
  const res = await fetch(SOURCE_URL(surah), { cf: { cacheTtl: 86400 } } as RequestInit);
  if (!res.ok) throw new Error(`sumber tafsir HTTP ${res.status}`);
  const json: any = await res.json();
  const texts: Record<string, string> = json?.[String(surah)]?.tafsir?.id?.kemenag?.text ?? {};
  return Object.entries(texts)
    .map(([ayah, text]) => ({ ayah: Number(ayah), text: String(text ?? '').trim() }))
    .filter((r) => Number.isInteger(r.ayah) && r.ayah > 0 && r.text);
};

/** Bisa diganti di tes. */
export const tafsirSource = { fetch: fetchSurahTafsir };

/**
 * Pastikan tafsir satu surah lengkap di D1. Bila jumlah barisnya kurang dari
 * [ayahCount] (belum pernah diisi atau dulu gagal di tengah), ambil ulang seluruh
 * surah dan tulis dalam satu batch (D1 menjalankan batch sebagai satu transaksi).
 */
export const ensureSurahTafsir = async (db: D1Database, surah: number, ayahCount: number) => {
  const have =
    (await db.prepare("SELECT COUNT(*) AS n FROM tafsir WHERE surah = ? AND source = 'kemenag'").bind(surah).first<{ n: number }>())
      ?.n ?? 0;
  if (have >= ayahCount) return have;
  const rows = (await tafsirSource.fetch(surah)).filter((r) => r.ayah <= ayahCount);
  if (rows.length === 0) return have;
  const stmt = db.prepare("INSERT OR REPLACE INTO tafsir (surah, ayah, source, text) VALUES (?, ?, 'kemenag', ?)");
  await db.batch(rows.map((r) => stmt.bind(surah, r.ayah, r.text)));
  return rows.length;
};
