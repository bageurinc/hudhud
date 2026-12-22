/**
 * import_doa_bahasa_en.mjs
 *
 * Memasukkan SEMUA doa Hisnul Muslim berbahasa Inggris dari dataset Hugging Face `M-AI-C/hisnulmuslim`
 * (Arab + transliterasi + terjemahan + rujukan, 132 bab / 268 doa; teks Inggris asalnya sunnah.com) ke
 * doa_bahasa_kategori + doa_bahasa (migrasi 0016), lang='en'. Konten Inggris berdiri sendiri: tidak
 * dicocokkan ke doa Indonesia, jadi tidak harus selengkap 530 doa Indonesia.
 * Lisensi dataset/terjemahan TIDAK jelas: keputusan pemilik proyek (Gin, 2026-12-22) memakainya dulu;
 * konfirmasi izin atau ganti sumbernya sebelum rilis publik.
 *
 * ID tetap: kategori 1000 + nomor urut bab, doa 100000 + nomor "Hisn al-Muslim N" (ref 'hisn:N').
 * Impor ulang menghapus lalu menulis ulang baris lang='en' saja.
 *
 * Usage (dari backend/):  node tools/import_doa_bahasa_en.mjs [--local] [--dry]
 */
import fs from 'fs';
import os from 'os';
import path from 'path';
import { execFileSync } from 'child_process';

const args = process.argv.slice(2);
const local = args.includes('--local'), dry = args.includes('--dry');
const LANG = 'en', KAT0 = 1000, DOA0 = 100000;
const ROWS = 'https://datasets-server.huggingface.co/rows?dataset=M-AI-C/hisnulmuslim&config=default&split=train';
const esc = (s) => (s == null ? 'NULL' : "'" + String(s).replace(/'/g, "''") + "'");
const getJson = async (u) => { for (let i = 0; i < 4; i++) { const r = await fetch(u, { headers: { 'user-agent': 'hudhud-import' } }); if (r.ok) return r.json(); await new Promise((r) => setTimeout(r, 1500 * (i + 1))); } throw new Error('gagal ' + u); };
const tidy = (s) => s.replace(/\s*\n\s*/g, ' ').replace(/\s{2,}/g, ' ').trim();
// penanda catatan kaki yang menempel pada kata ("O Allah,1")
const noFoot = (s) => s.replace(/(?<=[A-Za-z,.;:!?'’])\d{1,2}(?=[\s,.;:!?]|$)/g, '');

const raw = [];
const total = (await getJson(`${ROWS}&offset=0&length=1`)).num_rows_total;
for (let off = 0; off < total; off += 100) raw.push(...(await getJson(`${ROWS}&offset=${off}&length=100`)).rows.map((r) => r.row));

const kat = new Map(); // nama bab -> {id, nama, n}
const doa = [];
const used = new Set();
for (const r of raw) {
  const nama = tidy(r.title.replace(/^Chapter:\s*/i, ''));
  if (!kat.has(nama)) kat.set(nama, { id: KAT0 + kat.size + 1, nama, n: 0 });
  const k = kat.get(nama);
  k.n++;
  const parts = r.english.split(/\n\s*\n/).map((p) => p.trim()).filter(Boolean);
  const refAt = parts.findIndex((p, i) => i > 0 && /^Reference:/i.test(p));
  const bodyParts = refAt < 0 ? parts : parts.slice(0, refAt);
  const latin = bodyParts.length > 1 ? tidy(bodyParts[0]) : '';
  const terjemahan = noFoot(tidy((bodyParts.length > 1 ? bodyParts.slice(1) : bodyParts).join(' ')));
  const riwayat = refAt < 0 ? '' : tidy(parts.slice(refAt).join(' ').replace(/^Reference:\s*/i, ''));
  const arab = tidy(r.arabic);
  if (!terjemahan && !arab) continue;
  let no = Number((r.reference.match(/Hisn al-Muslim\s*(\d+)/i) || [])[1]);
  if (!no || used.has(no)) no = 1000 + doa.length; // jarang: nomor hilang/ganda
  used.add(no);
  doa.push({ id: DOA0 + no, ref: `hisn:${no}`, kat: k, urutan: k.n, nama, arab, latin, terjemahan, riwayat });
}
for (const d of doa) d.judul = d.kat.n > 1 ? `${d.nama} (${d.urutan})` : d.nama;
console.log(`sumber: ${raw.length} baris -> ${kat.size} bab, ${doa.length} doa (${doa.filter((d) => d.latin).length} dengan transliterasi, ${doa.filter((d) => d.riwayat).length} dengan rujukan)`);
console.log(doa.slice(0, 3).map((d) => `${d.id} ${d.judul} | ${d.latin.slice(0, 40)} | ${d.terjemahan.slice(0, 60)}`).join('\n'));
if (dry) process.exit(0);

const stmts = [`DELETE FROM doa_bahasa WHERE lang = '${LANG}';`, `DELETE FROM doa_bahasa_kategori WHERE lang = '${LANG}';`];
const katRows = [...kat.values()].map((k, i) => `(${k.id},'${LANG}',${i + 1},${esc(k.nama)},NULL)`);
for (let i = 0; i < katRows.length; i += 40) stmts.push('INSERT INTO doa_bahasa_kategori (id, lang, urutan, nama, icon) VALUES ' + katRows.slice(i, i + 40).join(',') + ';');
const doaRows = doa.map((d) => `(${d.id},'${LANG}',${d.kat.id},${esc(d.ref)},${d.urutan},${esc(d.judul)},${esc(d.arab)},${esc(d.latin)},${esc(d.terjemahan)},${esc(d.riwayat)})`);
for (let i = 0; i < doaRows.length; i += 20) stmts.push('INSERT INTO doa_bahasa (id, lang, kategori_id, ref, urutan, judul, teks_arab, teks_latin, terjemahan, riwayat) VALUES ' + doaRows.slice(i, i + 20).join(',') + ';');
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'doabhs-'));
for (let i = 0, f = 0; i < stmts.length; i += 5, f++) {
  const file = path.join(tmp, `doa-${String(f).padStart(4, '0')}.sql`);
  fs.writeFileSync(file, stmts.slice(i, i + 5).join('\n'));
  execFileSync('npx', ['wrangler', 'd1', 'execute', 'masjid-db', local ? '--local' : '--remote', '--file', file], { stdio: 'pipe' });
}
console.log(`ditulis ke D1 (${local ? 'lokal' : 'remote'})`);
