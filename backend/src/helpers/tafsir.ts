// Tafsir Kemenag RI (Tahlili), sumber JSON per surah dari proyek quran-json
// (https://github.com/rioastamal/quran-json, data dari quran.kemenag.go.id).
// Dipatok ke satu commit agar isi tidak berubah diam-diam.
const SOURCE_COMMIT = '73b1d5262f30695f5d17d9a61ce6b6af9b74aeda';
const SOURCE_URL = (surah: number) =>
  `https://raw.githubusercontent.com/rioastamal/quran-json/${SOURCE_COMMIT}/surah/${surah}.json`;

export const TAFSIR_SOURCES = {
  kemenag: { name: 'Tafsir Kemenag', kind: 'Tahlili', publisher: 'Kementerian Agama RI' },
} as const;

/** Ambil tafsir satu surah dari sumber dan simpan ke D1. Mengembalikan jumlah ayat tersimpan. */
export const fillSurahTafsir = async (db: D1Database, surah: number): Promise<number> => {
  const res = await fetch(SOURCE_URL(surah), { cf: { cacheTtl: 86400 } } as RequestInit);
  if (!res.ok) throw new Error(`sumber tafsir HTTP ${res.status}`);
  const json: any = await res.json();
  const texts: Record<string, string> = json?.[String(surah)]?.tafsir?.id?.kemenag?.text ?? {};
  const rows = Object.entries(texts)
    .map(([ayah, text]) => ({ ayah: Number(ayah), text: String(text ?? '').trim() }))
    .filter((r) => Number.isInteger(r.ayah) && r.ayah > 0 && r.text);
  const stmt = db.prepare('INSERT OR IGNORE INTO tafsir (surah, ayah, source, text) VALUES (?, ?, ?, ?)');
  for (let i = 0; i < rows.length; i += 50) {
    await db.batch(rows.slice(i, i + 50).map((r) => stmt.bind(surah, r.ayah, 'kemenag', r.text)));
  }
  return rows.length;
};
