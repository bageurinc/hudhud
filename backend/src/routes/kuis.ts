import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { overlayTerjemahan } from '../helpers/translate';

const kuis = new Hono<{ Bindings: Env }>();

export const SOAL_PER_HARI = 5;

/** Nomor hari (sejak 1970-01-01) dari tanggal YYYY-MM-DD; null bila tidak sah. */
export function dayNumber(date: string): number | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(date);
  if (!m) return null;
  const t = Date.UTC(+m[1], +m[2] - 1, +m[3]);
  const d = new Date(t);
  if (d.getUTCFullYear() !== +m[1] || d.getUTCMonth() !== +m[2] - 1 || d.getUTCDate() !== +m[3]) return null;
  return Math.floor(t / 86400000);
}

/** Urutan putar bank: tersebar merata antar kategori, supaya 5 soal sehari bervariasi kategorinya. */
export function urutanPutar<T extends { id: number; kategori: string }>(bank: T[]): T[] {
  const groups = new Map<string, T[]>();
  for (const r of [...bank].sort((a, b) => a.id - b.id)) {
    if (!groups.has(r.kategori)) groups.set(r.kategori, []);
    groups.get(r.kategori)!.push(r);
  }
  // proporsional: tiap kategori tersebar merata sepanjang putaran, jadi kategori yang lebih kecil tidak menumpuk di ujung
  const keyed: { r: T; k: number; g: number }[] = [];
  [...groups.values()].forEach((l, g) => l.forEach((r, i) => keyed.push({ r, k: (i + 0.5) / l.length, g })));
  keyed.sort((x, y) => x.k - y.k || x.g - y.g);
  const out = keyed.map((x) => x.r);
  return out;
}

// GET /api/v1/kuis/harian?date=YYYY-MM-DD&lang= — 5 soal untuk tanggal itu (sama untuk semua pengguna).
// Soal diputar bergiliran antar kategori; selama bank >= 5 x 30 soal, 30 hari berturut-turut tidak ada soal yang sama.
kuis.get('/harian', async (c) => {
  const date = c.req.query('date') || new Date().toISOString().slice(0, 10);
  const day = dayNumber(date);
  if (day == null) return apiResponse(c, 400, false, 'Tanggal harus YYYY-MM-DD', []);
  try {
    const { results } = await c.env.DB.prepare(
      'SELECT id, kategori, pertanyaan, opsi, benar, penjelasan FROM kuis_soal ORDER BY id ASC'
    ).all<any>();
    const bank = urutanPutar(results || []);
    if (!bank.length) return apiResponse(c, 200, true, 'Success', []);
    const n = Math.min(SOAL_PER_HARI, bank.length);
    const start = (day * SOAL_PER_HARI) % bank.length;
    const pick = Array.from({ length: n }, (_, i) => ({ ...bank[(start + i) % bank.length] }));
    const rows = await overlayTerjemahan(c, 'kuis_soal', pick, {
      pertanyaan: ['pertanyaan'], opsi: ['opsi'], penjelasan: ['penjelasan'],
    });
    const out = rows.map((r: any) => ({ ...r, opsi: JSON.parse(r.opsi) }));
    return apiResponse(c, 200, true, 'Success', out, { date, total: bank.length });
  } catch (e: any) {
    return apiResponse(c, 500, false, e.message, []);
  }
});

export default kuis;
