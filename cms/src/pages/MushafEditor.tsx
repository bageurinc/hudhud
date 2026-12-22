import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { del, errText, get, post, put } from '../api';

/** Kotak per mille [atas, kiri, bawah, kanan], sama dengan kolom D1 mushaf_ayah_coordinates. */
type Box = [number, number, number, number];
type Page = { id: number; hal: number; surat: string; file: string };
type Surah = { id: number; nama: string; asma: string; jumlah_ayat: number };
type Summary = Record<number, { published: number; draft: number }>;
type Row = {
  surah: number; ayah: number; surah_name: string; text: string;
  bounding_box: Box; marker_box: Box; highlight_boxes: Box[]; status: 'draft' | 'published';
};
type Entry = {
  surah: number; ayah: number; highlight: Box[]; marker: Box | null;
  hasDraft: boolean; hasPublished: boolean; dirty: boolean;
};
type Sel = { kind: 'hl'; i: number } | { kind: 'mk' } | null;
type Drag =
  | { type: 'draw'; kind: 'hl' | 'mk'; x0: number; y0: number; box: Box }
  | { type: 'move'; sel: NonNullable<Sel>; x0: number; y0: number; orig: Box };

const MODES = [
  { id: 'madinah', label: 'Madinah KFGQPC' },
  { id: 'indonesia', label: 'Standar Indonesia' },
  { id: 'tajwid', label: 'Tajwid' },
];
const key = (s: number, a: number) => `${s}:${a}`;
const clamp = (n: number) => Math.max(0, Math.min(1000, Math.round(n)));
const union = (boxes: Box[]): Box => [
  Math.min(...boxes.map((b) => b[0])), Math.min(...boxes.map((b) => b[1])),
  Math.max(...boxes.map((b) => b[2])), Math.max(...boxes.map((b) => b[3])),
];

function group(rows: Row[]): Map<string, Entry> {
  const m = new Map<string, Entry>();
  for (const r of [...rows].sort((a, b) => (a.status === 'draft' ? -1 : 1) - (b.status === 'draft' ? -1 : 1))) {
    const k = key(r.surah, r.ayah);
    const e = m.get(k);
    if (e) {
      if (r.status === 'draft') e.hasDraft = true; else e.hasPublished = true;
      continue;
    }
    m.set(k, {
      surah: r.surah, ayah: r.ayah, highlight: r.highlight_boxes, marker: r.marker_box,
      hasDraft: r.status === 'draft', hasPublished: r.status === 'published', dirty: false,
    });
  }
  return m;
}

export default function MushafEditor() {
  const [mode, setMode] = useState('madinah');
  const [pages, setPages] = useState<Page[]>([]);
  const [summary, setSummary] = useState<Summary>({});
  const [surahs, setSurahs] = useState<Surah[]>([]);
  const [seq, setSeq] = useState(1);
  const [entries, setEntries] = useState<Map<string, Entry>>(new Map());
  const [active, setActive] = useState<string | null>(null);
  const [tool, setTool] = useState<'hl' | 'mk'>('hl');
  const [sel, setSel] = useState<Sel>(null);
  const [drag, setDrag] = useState<Drag | null>(null);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const [busy, setBusy] = useState(false);
  const [arab, setArab] = useState<Record<number, Record<number, string>>>({});
  const [addS, setAddS] = useState(1);
  const [addA, setAddA] = useState(1);
  const canvas = useRef<HTMLDivElement>(null);

  const say = (ok: boolean, t: string) => setMsg({ ok, t });
  const page = pages.find((p) => p.id === seq);
  const dirtyCount = useMemo(() => [...entries.values()].filter((e) => e.dirty).length, [entries]);

  const loadSummary = useCallback(async () => {
    const rows = await get<{ id: number; published: number; draft: number }[]>(`/cms/mushaf/${mode}/summary`);
    setSummary(Object.fromEntries(rows.map((r) => [r.id, r])));
  }, [mode]);

  useEffect(() => {
    get<Surah[]>('/cms/mushaf/surah').then(setSurahs).catch((e) => say(false, errText(e)));
  }, []);
  useEffect(() => {
    setPages([]);
    get<Page[]>(`/cms/mushaf/${mode}/pages`).then((p) => { setPages(p); setSeq(p[0]?.id ?? 1); }).catch((e) => say(false, errText(e)));
    loadSummary().catch((e) => say(false, errText(e)));
  }, [mode, loadSummary]);

  const loadPage = useCallback(async () => {
    const rows = await get<Row[]>(`/cms/mushaf/${mode}/pages/${seq}/ayahs`);
    const g = group(rows);
    setEntries(g);
    setActive(null);
    setSel(null);
    const last = [...g.values()].sort((a, b) => a.surah - b.surah || a.ayah - b.ayah).pop();
    if (last) { setAddS(last.surah); setAddA(last.ayah + 1); }
  }, [mode, seq]);
  useEffect(() => {
    if (pages.length) loadPage().catch((e) => say(false, errText(e)));
  }, [pages.length, loadPage]);

  const loadArab = useCallback(async (s: number) => {
    if (arab[s]) return;
    try {
      const rows = await get<{ ayah: number; arab: string }[]>(`/cms/terjemahan/ayat?surah=${s}&lang=en`);
      setArab((a) => ({ ...a, [s]: Object.fromEntries(rows.map((r) => [r.ayah, r.arab])) }));
    } catch { /* teks Arab hanya bantuan */ }
  }, [arab]);
  const act = active ? entries.get(active) : undefined;
  useEffect(() => { if (act) loadArab(act.surah); }, [act?.surah]); // eslint-disable-line react-hooks/exhaustive-deps

  const patch = (k: string, fn: (e: Entry) => Entry) =>
    setEntries((m) => { const n = new Map(m); const e = n.get(k); if (e) n.set(k, { ...fn(e), dirty: true }); return n; });

  // ── kanvas ──
  const pos = (ev: React.PointerEvent) => {
    const r = canvas.current!.getBoundingClientRect();
    return { x: clamp(((ev.clientX - r.left) / r.width) * 1000), y: clamp(((ev.clientY - r.top) / r.height) * 1000) };
  };
  const boxOf = (e: Entry, s: NonNullable<Sel>): Box | null => (s.kind === 'mk' ? e.marker : e.highlight[s.i] ?? null);
  const setBox = (k: string, s: NonNullable<Sel>, b: Box) =>
    patch(k, (e) => s.kind === 'mk' ? { ...e, marker: b } : { ...e, highlight: e.highlight.map((x, i) => (i === s.i ? b : x)) });

  const down = (ev: React.PointerEvent) => {
    if (!active || ev.button !== 0) return;
    const { x, y } = pos(ev);
    canvas.current!.setPointerCapture(ev.pointerId);
    setDrag({ type: 'draw', kind: tool, x0: x, y0: y, box: [y, x, y, x] });
    setSel(null);
  };
  const downBox = (ev: React.PointerEvent, s: NonNullable<Sel>) => {
    if (!act || ev.button !== 0) return;
    ev.stopPropagation();
    const orig = boxOf(act, s);
    if (!orig) return;
    const { x, y } = pos(ev);
    canvas.current!.setPointerCapture(ev.pointerId);
    setSel(s);
    setDrag({ type: 'move', sel: s, x0: x, y0: y, orig });
  };
  const moveP = (ev: React.PointerEvent) => {
    if (!drag || !active) return;
    const { x, y } = pos(ev);
    if (drag.type === 'draw') {
      setDrag({ ...drag, box: [Math.min(drag.y0, y), Math.min(drag.x0, x), Math.max(drag.y0, y), Math.max(drag.x0, x)] });
    } else {
      const [t, l, b, r] = drag.orig;
      const dy = Math.max(-t, Math.min(1000 - b, y - drag.y0));
      const dx = Math.max(-l, Math.min(1000 - r, x - drag.x0));
      setBox(active, drag.sel, [t + dy, l + dx, b + dy, r + dx]);
    }
  };
  const up = () => {
    if (drag?.type === 'draw' && active) {
      const [t, l, b, r] = drag.box;
      if (b - t >= 5 && r - l >= 5) {
        if (drag.kind === 'mk') { patch(active, (e) => ({ ...e, marker: drag.box })); setSel({ kind: 'mk' }); }
        else {
          const i = entries.get(active)!.highlight.length;
          patch(active, (e) => ({ ...e, highlight: [...e.highlight, drag.box] }));
          setSel({ kind: 'hl', i });
        }
      }
    }
    setDrag(null);
  };
  const removeSel = useCallback(() => {
    if (!active || !sel) return;
    patch(active, (e) => sel.kind === 'mk' ? { ...e, marker: null } : { ...e, highlight: e.highlight.filter((_, i) => i !== sel.i) });
    setSel(null);
  }, [active, sel]);
  useEffect(() => {
    const h = (e: KeyboardEvent) => {
      if ((e.key === 'Delete' || e.key === 'Backspace') && !/INPUT|TEXTAREA|SELECT/.test((e.target as HTMLElement).tagName)) removeSel();
    };
    window.addEventListener('keydown', h);
    return () => window.removeEventListener('keydown', h);
  }, [removeSel]);

  // ── simpan ──
  const surahName = (id: number) => surahs.find((s) => s.id === id)?.nama ?? '';
  const payload = (e: Entry) => {
    if (!e.highlight.length) throw new Error(`Ayat ${e.surah}:${e.ayah}: gambar minimal satu kotak sorot`);
    const last = e.highlight[e.highlight.length - 1];
    const side = Math.min(last[2] - last[0], 60);
    const marker: Box = e.marker ?? [last[0], last[1], last[0] + side, last[1] + side]; // otomatis: ujung kiri baris terakhir
    return {
      surah: e.surah, ayah: e.ayah, surah_name: surahName(e.surah) || page?.surat,
      text: arab[e.surah]?.[e.ayah] ?? '',
      bounding_box: union([...e.highlight, marker]).map(clamp), marker_box: marker.map(clamp),
      highlight_boxes: e.highlight.map((b) => b.map(clamp)),
    };
  };
  const saveDirty = async () => {
    for (const e of entries.values()) if (e.dirty) await put(`/cms/mushaf/${mode}/pages/${seq}/ayahs`, payload(e));
  };
  const run = async (fn: () => Promise<string>) => {
    setBusy(true); setMsg(null);
    const keep = active;
    try {
      const t = await fn();
      await Promise.all([loadPage(), loadSummary()]);
      setActive(keep);
      say(true, t);
    } catch (e) { say(false, errText(e)); } finally { setBusy(false); }
  };
  const base = `/cms/mushaf/${mode}/pages/${seq}/ayahs`;

  const saveDraft = () => run(async () => { await saveDirty(); return 'Draf tersimpan'; });
  const publishActive = () => run(async () => {
    if (!act) throw new Error('Pilih ayat');
    await saveDirty();
    await post(`${base}/${act.surah}/${act.ayah}/publish`);
    return `Ayat ${act.surah}:${act.ayah} diterbitkan`;
  });
  const publishAll = () => run(async () => {
    await saveDirty();
    let n = 0;
    for (const e of entries.values()) {
      if (e.dirty || e.hasDraft) { await post(`${base}/${e.surah}/${e.ayah}/publish`); n++; }
    }
    return `${n} ayat diterbitkan`;
  });
  const removeAyah = (status: 'draft' | 'published') => run(async () => {
    if (!act) throw new Error('Pilih ayat');
    if (!confirm(`Hapus koordinat ${status === 'draft' ? 'draf' : 'terbit'} ayat ${act.surah}:${act.ayah}?`)) return 'Dibatalkan';
    await del(`${base}/${act.surah}/${act.ayah}?status=${status}`);
    return 'Koordinat dihapus';
  });
  const dropNew = () => {
    if (!active) return;
    setEntries((m) => { const n = new Map(m); n.delete(active); return n; });
    setActive(null); setSel(null);
  };
  const addAyah = () => {
    const s = surahs.find((x) => x.id === addS);
    if (!s || addA < 1 || addA > s.jumlah_ayat) return say(false, `Ayat harus 1–${s?.jumlah_ayat ?? '?'}`);
    const k = key(addS, addA);
    if (!entries.has(k)) setEntries((m) => new Map(m).set(k, { surah: addS, ayah: addA, highlight: [], marker: null, hasDraft: false, hasPublished: false, dirty: true }));
    setActive(k); setSel(null); setMsg(null);
    setAddA(addA + 1);
  };

  const sorted = [...entries.entries()].sort((a, b) => a[1].surah - b[1].surah || a[1].ayah - b[1].ayah);
  const selBox = act && sel ? boxOf(act, sel) : null;
  const drawBox = drag?.type === 'draw' ? drag.box : null;
  const style = (b: Box) => ({ top: `${b[0] / 10}%`, left: `${b[1] / 10}%`, height: `${(b[2] - b[0]) / 10}%`, width: `${(b[3] - b[1]) / 10}%` });
  const idx = pages.findIndex((p) => p.id === seq);
  const go = (d: number) => {
    if (dirtyCount && !confirm('Ada perubahan yang belum disimpan. Pindah halaman?')) return;
    const p = pages[idx + d]; if (p) setSeq(p.id);
  };

  return (
    <div>
      <div className="row card">
        <label>Mushaf
          <select value={mode} onChange={(e) => { if (!dirtyCount || confirm('Perubahan belum disimpan akan hilang. Lanjut?')) setMode(e.target.value); }}>
            {MODES.map((m) => <option key={m.id} value={m.id}>{m.label}</option>)}
          </select>
        </label>
        <button onClick={() => go(-1)} disabled={idx <= 0}>‹ Sebelumnya</button>
        <label style={{ flex: '0 0 110px' }}>Halaman
          <select value={seq} onChange={(e) => { const v = Number(e.target.value); if (!dirtyCount || confirm('Perubahan belum disimpan akan hilang. Lanjut?')) setSeq(v); }}>
            {pages.map((p) => <option key={p.id} value={p.id}>{p.hal} · {p.surat}</option>)}
          </select>
        </label>
        <button onClick={() => go(1)} disabled={idx < 0 || idx >= pages.length - 1}>Berikutnya ›</button>
        <span className="muted grow">
          Terisi: {Object.values(summary).filter((s) => s.published > 0).length}/{pages.length} halaman terbit ·
          {' '}{Object.values(summary).filter((s) => s.draft > 0).length} punya draf
        </span>
      </div>
      <div className="pages">
        {pages.map((p) => {
          const s = summary[p.id];
          return <button key={p.id} title={p.surat} className={`${s?.draft ? 'd' : s?.published ? 'p' : ''} ${p.id === seq ? 'cur' : ''}`}
            onClick={() => { if (!dirtyCount || confirm('Perubahan belum disimpan akan hilang. Lanjut?')) setSeq(p.id); }}>{p.hal}</button>;
        })}
      </div>

      <div className="mushaf">
        <div>
          <div ref={canvas} className="canvas" onPointerDown={down} onPointerMove={moveP} onPointerUp={up} onPointerCancel={up}
            style={{ cursor: active ? 'crosshair' : 'default' }}>
            {page && <img src={page.file} alt={`Halaman ${page.hal}`} draggable={false} />}
            {sorted.filter(([k]) => k !== active).flatMap(([k, e]) => e.highlight.map((b, i) => <div key={`${k}-${i}`} className="box other" style={style(b)} />))}
            {act && act.highlight.map((b, i) => (
              <div key={i} className={`box hl act ${sel?.kind === 'hl' && sel.i === i ? 'sel' : ''}`} style={style(b)} onPointerDown={(e) => downBox(e, { kind: 'hl', i })} />
            ))}
            {act?.marker && <div className={`box mk act ${sel?.kind === 'mk' ? 'sel' : ''}`} style={style(act.marker)} onPointerDown={(e) => downBox(e, { kind: 'mk' })} />}
            {drawBox && <div className={`box ${drag?.type === 'draw' && drag.kind === 'mk' ? 'mk' : 'hl'}`} style={style(drawBox)} />}
          </div>
          <p className="muted">Pilih ayat di kanan, lalu seret di gambar untuk menggambar kotak. Seret kotak untuk memindah, Delete untuk menghapus kotak terpilih.</p>
        </div>

        <div className="side">
          <div className="card">
            <strong>Ayat di halaman ini</strong>
            <div className="ayahs" style={{ margin: '8px 0' }}>
              {sorted.length === 0 && <span className="muted">Belum ada koordinat.</span>}
              {sorted.map(([k, e]) => (
                <button key={k} className={`${k === active ? 'on' : ''} ${e.hasDraft || (e.dirty) ? 'chip-d' : 'chip-p'}`} onClick={() => { setActive(k); setSel(null); }}
                  title={e.dirty ? 'belum disimpan' : e.hasDraft ? 'draf' : 'terbit'}>
                  {e.surah}:{e.ayah}{e.dirty ? ' •' : ''}
                </button>
              ))}
            </div>
            <div className="row">
              <label>Surah
                <select value={addS} onChange={(e) => setAddS(Number(e.target.value))}>
                  {surahs.map((s) => <option key={s.id} value={s.id}>{s.id}. {s.nama}</option>)}
                </select>
              </label>
              <label style={{ flex: '0 0 80px' }}>Ayat
                <input type="number" min={1} value={addA} onChange={(e) => setAddA(Number(e.target.value))} />
              </label>
              <button onClick={addAyah}>Tambah / pilih</button>
            </div>
            <p className="muted">Kuning = draf atau belum disimpan, hijau = terbit.</p>
          </div>

          {act && (
            <div className="card">
              <strong>{surahName(act.surah)} {act.surah}:{act.ayah}</strong>
              {arab[act.surah]?.[act.ayah] && <div className="arab">{arab[act.surah][act.ayah]}</div>}
              <div className="row" style={{ margin: '8px 0' }}>
                <button className={tool === 'hl' ? 'primary' : ''} onClick={() => setTool('hl')}>Gambar kotak sorot ({act.highlight.length})</button>
                <button className={tool === 'mk' ? 'primary' : ''} onClick={() => setTool('mk')}>Gambar penanda ayat {act.marker ? '✓' : '(otomatis)'}</button>
              </div>
              {selBox && (
                <div className="nums">
                  {(['atas', 'kiri', 'bawah', 'kanan'] as const).map((n, i) => (
                    <label key={n}>{n}
                      <input type="number" min={0} max={1000} value={Math.round(selBox[i])}
                        onChange={(e) => { const b = [...selBox] as Box; b[i] = clamp(Number(e.target.value)); setBox(active!, sel!, b); }} />
                    </label>
                  ))}
                </div>
              )}
              {sel && <button className="danger" onClick={removeSel} style={{ marginTop: 8 }}>Hapus kotak terpilih</button>}
              <p className="muted">Satu kotak per baris yang dilewati ayat. Penanda kosong = otomatis di ujung kiri baris terakhir.</p>
            </div>
          )}

          <div className="card">
            <div className="row">
              <button className="primary" onClick={saveDraft} disabled={busy || !dirtyCount}>Simpan draf ({dirtyCount})</button>
              <button onClick={publishActive} disabled={busy || !act}>Terbitkan ayat ini</button>
              <button onClick={publishAll} disabled={busy || !sorted.some(([, e]) => e.dirty || e.hasDraft)}>Terbitkan semua di halaman</button>
            </div>
            {act && (
              <div className="row" style={{ marginTop: 8 }}>
                {!act.hasDraft && !act.hasPublished && <button className="danger" onClick={dropNew}>Buang ayat baru</button>}
                {act.hasDraft && <button className="danger" onClick={() => removeAyah('draft')} disabled={busy}>Hapus draf</button>}
                {act.hasPublished && <button className="danger" onClick={() => removeAyah('published')} disabled={busy}>Hapus yang terbit</button>}
              </div>
            )}
            {msg && <p className={msg.ok ? 'ok' : 'error'}>{msg.t}</p>}
          </div>
        </div>
      </div>
    </div>
  );
}
