/**
 * Versi cache edge: bilangan yang dinaikkan CMS setiap ada perubahan data (tabel cms_meta, migrasi 0017).
 * Kunci Cache API memuat nilainya, jadi menaikkannya = semua entri lama tak terpakai lagi (purge tanpa daftar URL).
 * Dibaca dari D1 paling sering tiap EPOCH_TTL_MS per isolate, maka isolate lain bisa tertinggal beberapa detik.
 */
const EPOCH_TTL_MS = 5000;
let memo: { v: number; at: number } | null = null;

export async function cacheEpoch(db: D1Database): Promise<number> {
  const now = Date.now();
  if (memo && now - memo.at < EPOCH_TTL_MS) return memo.v;
  let v = 0;
  try {
    const row = await db.prepare("SELECT v FROM cms_meta WHERE k = 'cache_epoch'").first<{ v: number }>();
    v = row?.v ?? 0;
  } catch {
    v = 0; // tabel belum ada
  }
  memo = { v, at: now };
  return v;
}

export async function bumpCacheEpoch(db: D1Database): Promise<void> {
  try {
    await db.prepare(
      "INSERT INTO cms_meta (k, v) VALUES ('cache_epoch', 1) ON CONFLICT(k) DO UPDATE SET v = v + 1"
    ).run();
  } catch { /* tabel belum ada: tidak ada cache versi */ }
  memo = null;
}
