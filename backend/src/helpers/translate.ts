import { Context } from 'hono';
import { Env } from '../types/env';

/** ?lang=xx (en, zh, ja, ...) selain 'id'; null = Indonesia (bahasa dasar). Tervalidasi, aman dipakai sebagai nilai. */
export function reqLang(c: Context): string | null {
  const l = (c.req.query('lang') || '').toLowerCase();
  return /^[a-z]{2,3}(-[a-z0-9]{2,8})?$/.test(l) && l !== 'id' ? l : null;
}

/**
 * Timpa kolom teks pada `rows` dengan terjemahan dari konten_terjemahan bila ?lang diminta.
 * `fields` memetakan kolom sumber -> kunci pada baris respons (satu kolom bisa tampil di beberapa kunci,
 * mis. konten -> ['konten', 'isi']). Baris tanpa terjemahan tetap Indonesia. Jadi tanpa ?lang tidak ada query tambahan.
 * Mengembalikan baris yang sama (diubah di tempat); `bahasa` diisi kode bahasa bila ada kolom yang diterjemahkan, kalau tidak 'id'.
 */
export async function overlayTerjemahan<T extends Record<string, any>>(
  c: Context<{ Bindings: Env }>,
  tabel: string,
  rows: T[],
  fields: Record<string, string[]>,
  idKey = 'id'
): Promise<T[]> {
  const lang = reqLang(c);
  if (!lang || !rows.length) return rows;
  const ids = [...new Set(rows.map((r) => r[idKey]).filter((v) => v != null))];
  const map = new Map<string, string>();
  for (let i = 0; i < ids.length; i += 80) {
    const chunk = ids.slice(i, i + 80);
    const { results } = await c.env.DB.prepare(
      `SELECT ref_id, field, isi FROM konten_terjemahan
        WHERE tabel = ? AND lang = ? AND ref_id IN (${chunk.map(() => '?').join(',')})`
    ).bind(tabel, lang, ...chunk).all<{ ref_id: number; field: string; isi: string }>();
    for (const r of results || []) map.set(`${r.ref_id}:${r.field}`, r.isi);
  }
  for (const row of rows as Record<string, any>[]) {
    let hit = false;
    for (const [field, keys] of Object.entries(fields)) {
      const isi = map.get(`${row[idKey]}:${field}`);
      if (isi == null) continue;
      hit = true;
      for (const k of keys) row[k] = isi;
    }
    row.bahasa = hit ? lang : 'id';
  }
  return rows;
}
