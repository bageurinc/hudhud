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

// GET /api/v1/kuis/harian?date=YYYY-MM-DD&lang= — 5 soal untuk tanggal itu (sama untuk semua pengguna).
// Soal diputar berurutan dari bank, jadi tiap hari berbeda sampai bank habis lalu mengulang.
kuis.get('/harian', async (c) => {
  const date = c.req.query('date') || new Date().toISOString().slice(0, 10);
  const day = dayNumber(date);
  if (day == null) return apiResponse(c, 400, false, 'Tanggal harus YYYY-MM-DD', []);
  try {
    const { results } = await c.env.DB.prepare(
      'SELECT id, kategori, pertanyaan, opsi, benar, penjelasan FROM kuis_soal ORDER BY id ASC'
    ).all<any>();
    const bank = results || [];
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
