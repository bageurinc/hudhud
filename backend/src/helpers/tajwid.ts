/**
 * Anotasi tajwid per ayat: "mulai,akhir,urut;mulai,akhir,urut" (indeks UTF-16 pada ayat.teks_arab, akhir eksklusif,
 * urut = tajwid_hukum.urut). String kosong = tanpa hukum.
 */
export type TajwidSpan = [start: number, end: number, urut: number];

const SPAN_RE = /^\d{1,5},\d{1,5},\d{1,3}$/;

/** Parse + validasi; null bila format salah, tumpang tindih, di luar teks, atau hukum tak dikenal. */
export function parseAnotasi(raw: unknown, textLength: number, validUrut: Set<number>): TajwidSpan[] | null {
  if (typeof raw !== 'string') return null;
  if (raw === '') return [];
  const out: TajwidSpan[] = [];
  let last = 0;
  for (const part of raw.split(';')) {
    if (!SPAN_RE.test(part)) return null;
    const [s, e, u] = part.split(',').map(Number);
    if (s < last || e <= s || e > textLength || !validUrut.has(u)) return null;
    out.push([s, e, u]);
    last = e;
  }
  return out;
}

export const formatAnotasi = (spans: TajwidSpan[]) => spans.map((s) => s.join(',')).join(';');
