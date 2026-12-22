/**
 * import_doa_terjemahan_en.mjs
 *
 * Isi konten_terjemahan (tabel 'doa', field 'terjemahan', lang 'en') dari dataset Hisnul Muslim
 * Hugging Face `M-AI-C/hisnulmuslim` (Arab + Inggris, 268 doa; teks Inggris asalnya sunnah.com,
 * terjemahan Hisn al-Muslim). Lisensi dataset/terjemahan TIDAK jelas: keputusan pemilik proyek
 * (Gin, 2026-12-22) memakainya dulu; konfirmasi izin atau ganti sumbernya sebelum rilis publik.
 *
 * Tiap doa D1 dicocokkan lewat teks Arabnya (tanpa tag HTML, harakat, tatweel; hamza disatukan):
 *   1. teks sama persis, atau
 *   2. 40 huruf awal atau akhir sama, panjang sebanding (0.6-1.6x) dan kandidat tunggal.
 *   3. sangat mirip (Dice bigram >= 0.9, jelas di atas kandidat kedua, panjang 0.7-1.4x).
 * Yang tidak cocok tidak diisi: app jatuh ke terjemahan Indonesia. Judul doa tetap Indonesia.
 *
 * Usage (dari backend/):  node tools/import_doa_terjemahan_en.mjs [--local] [--dry]
 *   --dry : cetak statistik dan contoh, tidak menulis. Butuh CLOUDFLARE_API_TOKEN/ACCOUNT_ID untuk remote.
 */
import fs from 'fs';
import os from 'os';
import path from 'path';
import { execFileSync } from 'child_process';

const args = process.argv.slice(2);
const local = args.includes('--local'), dry = args.includes('--dry');
const ROWS = 'https://datasets-server.huggingface.co/rows?dataset=M-AI-C/hisnulmuslim&config=default&split=train';
const K = 40, FUZZY = 0.9;

const DIAC = /[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]/g;
const norm = (s) => s.replace(/<[^>]*>/g, ' ').replace(DIAC, '').replace(/[أإآٱ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/[^\u0621-\u064a]/g, '');
const bigrams = (t) => { const m = new Map(); for (let i = 0; i < t.length - 1; i++) m.set(t.slice(i, i + 2), (m.get(t.slice(i, i + 2)) || 0) + 1); return m; };
const dice = (a, b) => { let i = 0, na = 0, nb = 0; for (const v of a.values()) na += v; for (const v of b.values()) nb += v; for (const [k, v] of a) i += Math.min(v, b.get(k) || 0); return (2 * i) / (na + nb || 1); };
const esc = (s) => "'" + s.replace(/'/g, "''") + "'";
const getJson = async (u) => { for (let i = 0; i < 4; i++) { const r = await fetch(u, { headers: { 'user-agent': 'hudhud-import' } }); if (r.ok) return r.json(); await new Promise((r) => setTimeout(r, 1500 * (i + 1))); } throw new Error('gagal ' + u); };

// 1. dataset Hisnul Muslim -> {ar (normalisasi), en (terjemahan saja)}
const hisn = [];
for (let off = 0; off < 268; off += 100) {
  for (const { row } of (await getJson(`${ROWS}&offset=${off}&length=100`)).rows) {
    const parts = row.english.split(/\n\s*\n/).map((p) => p.trim());
    const refAt = parts.findIndex((p, i) => i > 0 && /^Reference:/i.test(p));
    const body = (refAt < 0 ? parts.slice(1) : parts.slice(1, refAt)).join(' ').replace(/\s*\n\s*/g, ' ').replace(/\s{2,}/g, ' ').replace(/(?<=[A-Za-z,.;:!?'’])\d{1,2}(?=[\s,.;:!?]|$)/g, '').trim(); // buang penanda catatan kaki ("O Allah,1")
    const ar = norm(row.arabic);
    if (ar.length >= 8 && body) hisn.push({ ar, en: body });
  }
}
console.log(`hisnulmuslim: ${hisn.length} doa Arab+Inggris`);

// 2. doa D1
const d1 = (sql) => JSON.parse(execFileSync('npx', ['wrangler', 'd1', 'execute', 'masjid-db', local ? '--local' : '--remote', '--json', '--command', sql], { stdio: ['ignore', 'pipe', 'inherit'], maxBuffer: 1 << 28 }).toString())[0].results;
const doa = d1("SELECT id, judul, teks_arab FROM doa WHERE teks_arab <> ''");

// 3. cocokkan
const out = new Map(), samples = [], fuzzy = [], border = [];
for (const r of doa) {
  const t = norm(r.teks_arab);
  if (t.length < 8) continue;
  let cand = hisn.filter((h) => h.ar === t);
  if (!cand.length && t.length >= 2 * K) {
    cand = hisn.filter((h) => {
      const ratio = h.ar.length / t.length;
      return h.ar.length >= 2 * K && ratio >= 0.6 && ratio <= 1.6 && (h.ar.slice(0, K) === t.slice(0, K) || h.ar.slice(-K) === t.slice(-K));
    });
  }
  const uniq = [...new Set(cand.map((c) => c.en))];
  if (uniq.length === 1) { out.set(r.id, uniq[0]); if (samples.length < 12) samples.push(`${r.id} ${r.judul} => ${uniq[0].slice(0, 80)}`); continue; }
  if (uniq.length > 1) continue;
  // 3. mirip (Dice bigram): terbaik >= FUZZY, jelas lebih tinggi dari kedua, panjang sebanding
  const g = bigrams(t);
  const scored = hisn.map((h) => ({ h, s: dice(g, bigrams(h.ar)), ratio: h.ar.length / t.length })).sort((a, b) => b.s - a.s);
  const [b1, b2] = scored;
  if (b1.s >= FUZZY && b1.ratio >= 0.7 && b1.ratio <= 1.4 && b1.s - (b2?.s ?? 0) >= 0.05) { out.set(r.id, b1.h.en); fuzzy.push(`${b1.s.toFixed(2)} ${r.id} ${r.judul.slice(0, 40)} => ${b1.h.en.slice(0, 60)}`); }
  else if (b1.s >= 0.7) border.push(`${b1.s.toFixed(2)} (r=${b1.ratio.toFixed(2)}, 2nd ${(b2?.s ?? 0).toFixed(2)}) ${r.id} ${r.judul.slice(0, 40)} => ${b1.h.en.slice(0, 60)}`);
}
console.log(`doa: ${out.size}/${doa.length} cocok dari ${doa.length} berteks Arab`);
console.log(samples.join('\n'));
console.log(`mirip (>=${FUZZY}): ${fuzzy.length}\n` + fuzzy.join('\n'));
console.log(`batas (0.7-${FUZZY}, tidak ditulis): ${border.length}\n` + border.slice(0, 40).join('\n'));
if (dry) process.exit(0);

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'doa-'));
const rows = [...out].map(([id, txt]) => `('doa',${id},'terjemahan','en',${esc(txt)})`);
const stmts = ["DELETE FROM konten_terjemahan WHERE tabel = 'doa' AND lang = 'en' AND field = 'terjemahan';"];
for (let i = 0; i < rows.length; i += 40) stmts.push('INSERT OR REPLACE INTO konten_terjemahan (tabel, ref_id, field, lang, isi) VALUES ' + rows.slice(i, i + 40).join(',') + ';');
for (let i = 0, f = 0; i < stmts.length; i += 5, f++) {
  const file = path.join(tmp, `doa-${String(f).padStart(4, '0')}.sql`);
  fs.writeFileSync(file, stmts.slice(i, i + 5).join('\n'));
  execFileSync('npx', ['wrangler', 'd1', 'execute', 'masjid-db', local ? '--local' : '--remote', '--file', file], { stdio: 'pipe' });
}
console.log(`ditulis ke D1 (${local ? 'lokal' : 'remote'})`);
