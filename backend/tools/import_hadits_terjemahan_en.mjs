/**
 * import_hadits_terjemahan_en.mjs
 *
 * Isi hadits_terjemahan (lang='en') untuk Kutubus Sittah + Muwaththa' Malik dari
 * fawazahmed0/hadith-api (commit dipasang di HADITH_API_COMMIT). Penomoran edisi Inggris
 * berbeda dengan hadits_konten, jadi tiap hadits dicocokkan lewat teks Arabnya:
 *   1. seluruh teks (tanpa harakat) sama persis, atau
 *   2. 60 huruf terakhir / pertama sama dan panjang teks sebanding (>= 120 huruf),
 *      kandidat terdekat harus jelas lebih dekat dari yang kedua.
 * Yang tidak cocok tidak diisi: app jatuh ke Indonesia dan memberi label.
 * Lisensi terjemahan (Muhsin Khan, Siddiqui, dll.) belum dikonfirmasi: konfirmasi
 * sebelum rilis publik.
 *
 * Usage (dari backend/):  node tools/import_hadits_terjemahan_en.mjs [--local] [--dry] [kitab ...]
 *   --dry : hanya cetak statistik, tidak menulis ke D1.
 * Butuh CLOUDFLARE_API_TOKEN/ACCOUNT_ID untuk --remote.
 */
import fs from 'fs';
import os from 'os';
import path from 'path';
import { execFileSync } from 'child_process';

const COMMIT = process.env.HADITH_API_COMMIT || 'df57907be35291c91ad6a6691180e22ca9920784';
const RAW = `https://raw.githubusercontent.com/fawazahmed0/hadith-api/${COMMIT}/editions`;
const API = (process.env.WORKER_URL || 'https://marbot-api.ginteknologi.workers.dev') + '/api/v1/hadits/detail';
const BOOKS = {
  bukhari: ['bukhari', 'bukhari'], muslim: ['muslim', 'muslim'], abudaud: ['abudawud', 'abudawud'],
  tirmidzi: ['tirmidhi', 'tirmidhi'], nasai: ['nasai', 'nasai'], ibnumajah: ['ibnmajah', 'ibnmajah'], malik: ['malik', 'malik'],
};
const args = process.argv.slice(2);
const local = args.includes('--local'), dry = args.includes('--dry');
const targets = args.filter((a) => !a.startsWith('--'));
const K = 60;

const DIAC = /[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]/g;
const norm = (s) => s.replace(DIAC, '').replace(/[أإآٱ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/[^\u0621-\u064a]/g, '');
const getJson = async (u) => { for (let i = 0; i < 4; i++) { const r = await fetch(u, { headers: { 'user-agent': 'hudhud-import' } }); if (r.ok) return r.json(); await new Promise((r) => setTimeout(r, 1000 * (i + 1))); } throw new Error('gagal ' + u); };
const esc = (s) => "'" + s.replace(/'/g, "''") + "'";

async function dbRows(table) {
  const first = await getJson(`${API}/${table}?limit=100&page=1`);
  const rows = [...first.data];
  for (let p = 2; p <= first.totalPages; p++) rows.push(...(await getJson(`${API}/${table}?limit=100&page=${p}`)).data);
  return rows;
}

async function match(table, [eng, ara]) {
  const en = new Map((await getJson(`${RAW}/eng-${eng}.json`)).hadiths.filter((h) => h.text.trim()).map((h) => [h.hadithnumber, h.text.trim()]));
  const L = new Map(), full = new Map(), tail = new Map(), head = new Map();
  const add = (m, k, n) => (m.get(k) ?? m.set(k, []).get(k)).push(n);
  for (const h of (await getJson(`${RAW}/ara-${ara}.json`)).hadiths) {
    if (!en.has(h.hadithnumber)) continue;
    const t = norm(h.text); L.set(h.hadithnumber, t.length);
    add(full, t, h.hadithnumber); add(tail, t.slice(-K), h.hadithnumber); add(head, t.slice(0, K), h.hadithnumber);
  }
  const out = new Map();
  for (const r of await dbRows(table)) {
    const t = norm(r.Isi_Arab);
    if (t.length < 20) continue;
    for (const [name, idx, key] of [['full', full, t], ['tail', tail, t.slice(-K)], ['head', head, t.slice(0, K)]]) {
      const c = [...new Set(idx.get(key) ?? [])].sort((a, b) => Math.abs(L.get(a) - t.length) - Math.abs(L.get(b) - t.length));
      if (!c.length) continue;
      const d0 = Math.abs(L.get(c[0]) - t.length);
      const ok = name === 'full' || (t.length >= 120 && L.get(c[0]) / t.length >= 0.6 && L.get(c[0]) / t.length <= 1.6 && (c.length === 1 || Math.abs(L.get(c[1]) - t.length) > 2 * d0 + 5));
      if (ok) { out.set(r.NoHdt, en.get(c[0])); break; }
    }
    }
  return { out, total: (await dbRows(table)).length };
}

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'hdt-'));
for (const [table, ed] of Object.entries(BOOKS)) {
  if (targets.length && !targets.includes(table)) continue;
  const { out, total } = await match(table, ed);
  console.log(`${table}: ${out.size}/${total} cocok (${((out.size / total) * 100).toFixed(1)}%)`);
  if (dry) continue;
  const rows = [...out].map(([no, txt]) => `(${esc(table)},${no},'en',${esc(txt)})`);
  const lines = ['DELETE FROM hadits_terjemahan WHERE lang = \'en\' AND namaTabel = ' + esc(table) + ';'];
  for (let i = 0; i < rows.length; i += 40) lines.push('INSERT OR REPLACE INTO hadits_terjemahan (namaTabel, NoHdt, lang, isi) VALUES ' + rows.slice(i, i + 40).join(',') + ';');
  // satu berkas per ~100 baris supaya tiap eksekusi D1 kecil
  for (let i = 0, f = 0; i < lines.length; i += 5, f++) {
    const file = path.join(tmp, `${table}-${String(f).padStart(4, '0')}.sql`);
    fs.writeFileSync(file, lines.slice(i, i + 5).join('\n'));
    execFileSync('npx', ['wrangler', 'd1', 'execute', 'masjid-db', local ? '--local' : '--remote', '--file', file], { stdio: 'pipe' });
  }
  console.log(`${table}: ditulis ke D1 (${local ? 'lokal' : 'remote'})`);
}
