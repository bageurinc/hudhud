import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { errText, get, put } from '../api';

type Hukum = {
  kode: string; urut: number; warna_terang: string; warna_gelap: string;
  judul_id: string; judul_en: string; deskripsi_id: string; deskripsi_en: string; aktif: number;
};
type Ringkasan = { id: number; nama: string; total: number; diverifikasi: number; diubah: number };
type Span = [number, number, number]; // mulai, akhir (eksklusif), urut hukum
type Row = {
  ayah: number; arab: string; panjang: number | null; anotasi: string | null;
  sumber: string | null; diverifikasi: number | null; catatan: string | null;
};
type Cell = { ayah: number; arab: string; spans: Span[]; ver: boolean; note: string; orig: string; has: boolean };

const parse = (s: string | null): Span[] =>
  s ? s.split(';').map((p) => p.split(',').map(Number) as Span) : [];
const fmt = (sp: Span[]) => sp.map((s) => s.join(',')).join(';');
const MARK = /\p{Mn}/u;

/** Geser batas ke batas gugus huruf: awal mundur ke huruf dasar, akhir maju melewati harakat. */
function snap(text: string, a: number, b: number): [number, number] {
  while (a > 0 && MARK.test(text[a] ?? '')) a--;
  while (b < text.length && MARK.test(text[b] ?? '')) b++;
  return [a, b];
}

function Ayah({ cell, hk, onChange }: { cell: Cell; hk: Hukum[]; onChange: (c: Cell) => void }) {
  const box = useRef<HTMLDivElement>(null);
  const [pick, setPick] = useState(hk[0]?.urut ?? 1);
  const color = (u: number) => hk.find((h) => h.urut === u)?.warna_terang ?? '#999';
  const name = (u: number) => hk.find((h) => h.urut === u)?.judul_id ?? `#${u}`;

  const parts = useMemo(() => {
    const out: { t: string; u?: number }[] = [];
    let pos = 0;
    for (const [s, e, u] of cell.spans) {
      if (s > pos) out.push({ t: cell.arab.slice(pos, s) });
      out.push({ t: cell.arab.slice(s, e), u });
      pos = e;
    }
    if (pos < cell.arab.length) out.push({ t: cell.arab.slice(pos) });
    return out;
  }, [cell.arab, cell.spans]);

  const addFromSelection = () => {
    const sel = window.getSelection();
    if (!sel || sel.rangeCount === 0 || sel.isCollapsed || !box.current) return;
    const r = sel.getRangeAt(0);
    if (!box.current.contains(r.startContainer) || !box.current.contains(r.endContainer)) return;
    const pre = document.createRange();
    pre.selectNodeContents(box.current);
    pre.setEnd(r.startContainer, r.startOffset);
    const start = pre.toString().length;
    const [a, b] = snap(cell.arab, start, start + r.toString().length);
    const kept = cell.spans.filter(([s, e]) => e <= a || s >= b); // yang tumpang tindih diganti
    const spans = [...kept, [a, b, pick] as Span].sort((x, y) => x[0] - y[0]);
    onChange({ ...cell, spans });
    sel.removeAllRanges();
  };

  const dirty = fmt(cell.spans) !== cell.orig;
  return (
    <div className={`card tj ${dirty ? 'dirty' : ''}`}>
      <div className="row">
        <b>Ayat {cell.ayah}</b>
        <label className="chk"><input type="checkbox" checked={cell.ver}
          onChange={(e) => onChange({ ...cell, ver: e.target.checked })} /> Terverifikasi</label>
        {!cell.has && <span className="error">belum ada anotasi</span>}
      </div>
      <div className="arab" ref={box} onMouseUp={() => undefined}>
        {parts.map((p, i) => (p.u ? <span key={i} style={{ color: color(p.u) }} title={name(p.u)}>{p.t}</span> : <span key={i}>{p.t}</span>))}
      </div>
      <div className="row">
        <label className="grow">Hukum untuk teks yang diblok
          <select value={pick} onChange={(e) => setPick(Number(e.target.value))}>
            {hk.map((h) => <option key={h.urut} value={h.urut}>{h.judul_id}</option>)}
          </select>
        </label>
        <button onMouseDown={(e) => e.preventDefault()} onClick={addFromSelection}>Tandai blok</button>
        <button className="danger" disabled={!cell.spans.length} onClick={() => onChange({ ...cell, spans: [] })}>Hapus semua</button>
      </div>
      <div className="spans">
        {cell.spans.map(([s, e, u], i) => (
          <span key={`${s}-${e}`} className="span">
            <i style={{ background: color(u) }} />
            <span className="arab-s">{cell.arab.slice(s, e)}</span>
            <select value={u} onChange={(ev) => onChange({ ...cell, spans: cell.spans.map((x, j) => (j === i ? [s, e, Number(ev.target.value)] : x)) })}>
              {hk.map((h) => <option key={h.urut} value={h.urut}>{h.judul_id}</option>)}
            </select>
            <button className="link" onClick={() => onChange({ ...cell, spans: cell.spans.filter((_, j) => j !== i) })}>hapus</button>
          </span>
        ))}
      </div>
      <input placeholder="Catatan verifikasi (opsional)" value={cell.note} onChange={(e) => onChange({ ...cell, note: e.target.value })} />
    </div>
  );
}

function HukumPanel() {
  const [rows, setRows] = useState<Hukum[]>([]);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const load = useCallback(() => get<Hukum[]>('/cms/tajwid/hukum').then(setRows).catch((e) => setMsg({ ok: false, t: errText(e) })), []);
  useEffect(() => { load(); }, [load]);
  const set = (k: string, patch: Partial<Hukum>) => setRows(rows.map((r) => (r.kode === k ? { ...r, ...patch } : r)));
  const save = async (r: Hukum) => {
    try {
      await put(`/cms/tajwid/hukum/${r.kode}`, {
        warna_terang: r.warna_terang, warna_gelap: r.warna_gelap, judul_id: r.judul_id, judul_en: r.judul_en,
        deskripsi_id: r.deskripsi_id, deskripsi_en: r.deskripsi_en, aktif: !!r.aktif,
      });
      setMsg({ ok: true, t: `${r.judul_id} tersimpan` });
    } catch (e) { setMsg({ ok: false, t: errText(e) }); }
  };
  return (
    <div className="card">
      <p className="muted">Warna dan teks legenda yang dipakai app. Nonaktif = hukum tidak diwarnai dan hilang dari legenda.</p>
      {msg && <p className={msg.ok ? 'ok' : 'error'}>{msg.t}</p>}
      {rows.map((r) => (
        <div key={r.kode} className="hk">
          <label>Terang <input type="color" value={r.warna_terang} onChange={(e) => set(r.kode, { warna_terang: e.target.value })} /></label>
          <label>Gelap <input type="color" value={r.warna_gelap} onChange={(e) => set(r.kode, { warna_gelap: e.target.value })} /></label>
          <label>Judul ID <input value={r.judul_id} onChange={(e) => set(r.kode, { judul_id: e.target.value })} /></label>
          <label>Judul EN <input value={r.judul_en} onChange={(e) => set(r.kode, { judul_en: e.target.value })} /></label>
          <label className="w2">Deskripsi ID <input value={r.deskripsi_id} onChange={(e) => set(r.kode, { deskripsi_id: e.target.value })} /></label>
          <label className="w2">Deskripsi EN <input value={r.deskripsi_en} onChange={(e) => set(r.kode, { deskripsi_en: e.target.value })} /></label>
          <label className="chk"><input type="checkbox" checked={!!r.aktif} onChange={(e) => set(r.kode, { aktif: e.target.checked ? 1 : 0 })} /> Aktif</label>
          <button className="primary" onClick={() => save(r)}>Simpan</button>
        </div>
      ))}
    </div>
  );
}

export default function Tajwid() {
  const [view, setView] = useState<'ayat' | 'hukum'>('ayat');
  const [hk, setHk] = useState<Hukum[]>([]);
  const [sum, setSum] = useState<Ringkasan[]>([]);
  const [surah, setSurah] = useState(1);
  const [cells, setCells] = useState<Cell[]>([]);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);

  const loadSum = useCallback(() => get<Ringkasan[]>('/cms/tajwid/ringkasan').then(setSum).catch((e) => setMsg({ ok: false, t: errText(e) })), []);
  useEffect(() => {
    get<Hukum[]>('/cms/tajwid/hukum').then(setHk).catch((e) => setMsg({ ok: false, t: errText(e) }));
    loadSum();
  }, [loadSum]);

  useEffect(() => {
    setCells([]);
    get<Row[]>(`/cms/tajwid/ayat?surah=${surah}`)
      .then((rows) => setCells(rows.map((r) => ({
        ayah: r.ayah, arab: r.arab, spans: parse(r.anotasi), ver: !!r.diverifikasi, note: r.catatan ?? '',
        orig: r.anotasi ?? '', has: r.anotasi !== null,
      }))))
      .catch((e) => setMsg({ ok: false, t: errText(e) }));
  }, [surah]);

  const dirty = cells.filter((c) => fmt(c.spans) !== c.orig);
  const save = async () => {
    setBusy(true); setMsg(null);
    try {
      const items = cells.map((c) => ({
        surah, ayah: c.ayah, diverifikasi: c.ver, catatan: c.note,
        ...(fmt(c.spans) !== c.orig || !c.has ? { anotasi: fmt(c.spans) } : {}),
      }));
      for (let i = 0; i < items.length; i += 50) await put('/cms/tajwid/ayat', { items: items.slice(i, i + 50) });
      setCells(cells.map((c) => ({ ...c, orig: fmt(c.spans), has: true })));
      setMsg({ ok: true, t: `${dirty.length} ayat diubah, ${cells.length} disimpan` });
      loadSum();
    } catch (e) { setMsg({ ok: false, t: errText(e) }); } finally { setBusy(false); }
  };

  return (
    <>
      <div className="tabs">
        <button className={view === 'ayat' ? 'on' : ''} onClick={() => setView('ayat')}>Verifikasi ayat</button>
        <button className={view === 'hukum' ? 'on' : ''} onClick={() => setView('hukum')}>Warna & legenda</button>
      </div>
      {view === 'hukum' ? <HukumPanel /> : (
        <>
          <div className="row">
            <label className="grow">Surah
              <select value={surah} onChange={(e) => setSurah(Number(e.target.value))}>
                {sum.map((s) => (
                  <option key={s.id} value={s.id}>{s.id}. {s.nama} — {s.diverifikasi}/{s.total} terverifikasi{s.diubah ? `, ${s.diubah} dikoreksi` : ''}</option>
                ))}
              </select>
            </label>
          </div>
          <p className="muted">Blok huruf pada teks Arab, pilih hukum, lalu “Tandai blok” (menggantikan tanda lama yang tumpang tindih). Warna di sini memakai warna tema terang. Perubahan tampil di app setelah disimpan (paling lama beberapa menit karena cache app).</p>
          <div className="items">
            {cells.map((c, i) => (
              <Ayah key={c.ayah} cell={c} hk={hk} onChange={(n) => setCells(cells.map((x, j) => (j === i ? n : x)))} />
            ))}
          </div>
          <div className="sticky">
            <button className="primary" disabled={busy || !cells.length} onClick={save}>Simpan surah ini</button>
            <span className="muted">{dirty.length} ayat dengan anotasi diubah</span>
            {msg && <span className={msg.ok ? 'ok' : 'error'}>{msg.t}</span>}
          </div>
        </>
      )}
    </>
  );
}
