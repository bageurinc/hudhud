import { useCallback, useEffect, useState } from 'react';
import { errText, get, put } from '../api';

type Kind = 'ayat' | 'hadits' | 'konten' | 'kisah';
type Lang = { lang: string; total: number };
const KINDS: { id: Kind; label: string }[] = [
  { id: 'ayat', label: "Al-Qur'an" },
  { id: 'hadits', label: 'Hadits' },
  { id: 'konten', label: 'Doa, Dzikir, Artikel, dll' },
  { id: 'kisah', label: 'Kisah' },
];

/** Satu baris editor: teks dasar (Indonesia) di kiri, terjemahan di kanan. */
type Cell = { id: string; title: string; label?: string; base: string; text: string; orig: string; arab?: string };
type Saver = (cells: Cell[]) => Promise<void>;

function Editor({ cells, setCells, save, rtlBase }: { cells: Cell[]; setCells: (c: Cell[]) => void; save: Saver; rtlBase?: boolean }) {
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const dirty = cells.filter((c) => c.text.trim() !== c.orig.trim());
  const doSave = async () => {
    setBusy(true); setMsg(null);
    try {
      for (let i = 0; i < dirty.length; i += 50) await save(dirty.slice(i, i + 50));
      setCells(cells.map((c) => ({ ...c, orig: c.text.trim() })));
      setMsg({ ok: true, t: `${dirty.length} tersimpan` });
    } catch (e) { setMsg({ ok: false, t: errText(e) }); } finally { setBusy(false); }
  };
  useEffect(() => {
    const h = (e: BeforeUnloadEvent) => { if (dirty.length) e.preventDefault(); };
    window.addEventListener('beforeunload', h);
    return () => window.removeEventListener('beforeunload', h);
  });
  return (
    <>
      <div className="items">
        {cells.map((c, i) => (
          <div key={c.id} className={`item card ${c.text.trim() !== c.orig.trim() ? 'dirty' : ''}`}>
            <div>
              <div className="muted"><b>{c.title}</b>{c.label ? ` · ${c.label}` : ''}</div>
              {c.arab && <div className="arab">{c.arab}</div>}
              <div className="base" dir={rtlBase ? 'rtl' : undefined}>{c.base}</div>
            </div>
            <textarea rows={Math.min(14, Math.max(3, Math.ceil(c.base.length / 60)))} value={c.text} placeholder="Terjemahan…"
              onChange={(e) => setCells(cells.map((x, j) => (j === i ? { ...x, text: e.target.value } : x)))} />
          </div>
        ))}
        {cells.length === 0 && <p className="muted">Tidak ada data.</p>}
      </div>
      <div className="sticky">
        <button className="primary" onClick={doSave} disabled={busy || !dirty.length}>Simpan ({dirty.length})</button>
        <span className="muted">Kosongkan kolom untuk menghapus terjemahan (app kembali ke Indonesia).</span>
        {msg && <span className={msg.ok ? 'ok' : 'error'}>{msg.t}</span>}
      </div>
    </>
  );
}

function Pager({ page, total, size, onPage }: { page: number; total: number; size: number; onPage: (p: number) => void }) {
  const last = Math.max(1, Math.ceil(total / size));
  return (
    <div className="row" style={{ marginTop: 12 }}>
      <button onClick={() => onPage(page - 1)} disabled={page <= 1}>‹</button>
      <span>Halaman {page} / {last} <span className="muted">({total} data)</span></span>
      <button onClick={() => onPage(page + 1)} disabled={page >= last}>›</button>
    </div>
  );
}

function Ayat({ lang }: { lang: string }) {
  const [surahs, setSurahs] = useState<{ id: number; nama: string; jumlah_ayat: number }[]>([]);
  const [surah, setSurah] = useState(1);
  const [cells, setCells] = useState<Cell[]>([]);
  const [err, setErr] = useState('');
  useEffect(() => { get('/cms/terjemahan/ayat/surah').then(setSurahs).catch((e) => setErr(errText(e))); }, []);
  useEffect(() => {
    setErr('');
    get<any[]>(`/cms/terjemahan/ayat?surah=${surah}&lang=${lang}`).then((rows) =>
      setCells(rows.map((r) => ({ id: String(r.ayah), title: `${surah}:${r.ayah}`, base: r.base, arab: r.arab, text: r.text ?? '', orig: r.text ?? '' })))
    ).catch((e) => setErr(errText(e)));
  }, [surah, lang]);
  const save: Saver = async (cs) => { await put('/cms/terjemahan/ayat', { lang, items: cs.map((c) => ({ surah, ayah: Number(c.id), text: c.text })) }); };
  const done = cells.filter((c) => c.orig).length;
  return (
    <>
      <div className="row">
        <label>Surah
          <select value={surah} onChange={(e) => setSurah(Number(e.target.value))}>
            {surahs.map((s) => <option key={s.id} value={s.id}>{s.id}. {s.nama} ({s.jumlah_ayat})</option>)}
          </select>
        </label>
        <span className="muted">Terisi {done}/{cells.length}</span>
      </div>
      {err && <p className="error">{err}</p>}
      <Editor cells={cells} setCells={setCells} save={save} />
    </>
  );
}

function Hadits({ lang }: { lang: string }) {
  const [kitab, setKitab] = useState('');
  const [list, setList] = useState<{ kitab: string; nama: string; jumlah: number }[]>([]);
  const [page, setPage] = useState(1);
  const [total, setTotal] = useState(0);
  const [cells, setCells] = useState<Cell[]>([]);
  const [err, setErr] = useState('');
  const size = 20;
  useEffect(() => { get<any[]>('/cms/terjemahan/hadits/kitab').then((l) => { setList(l); setKitab(l[0]?.kitab ?? ''); }).catch((e) => setErr(errText(e))); }, []);
  useEffect(() => { setPage(1); }, [kitab, lang]);
  useEffect(() => {
    if (!kitab) return;
    setErr('');
    get<any>(`/cms/terjemahan/hadits?kitab=${kitab}&lang=${lang}&page=${page}&size=${size}`).then((r) => {
      setTotal(r.total);
      setCells(r.items.map((h: any) => ({ id: String(h.no), title: `No. ${h.no}`, base: h.base, arab: h.arab, text: h.text ?? '', orig: h.text ?? '' })));
    }).catch((e) => setErr(errText(e)));
  }, [kitab, lang, page]);
  const save: Saver = async (cs) => { await put('/cms/terjemahan/hadits', { lang, items: cs.map((c) => ({ kitab, no: Number(c.id), text: c.text })) }); };
  return (
    <>
      <div className="row">
        <label>Kitab
          <select value={kitab} onChange={(e) => setKitab(e.target.value)}>
            {list.map((k) => <option key={k.kitab} value={k.kitab}>{k.nama} ({k.jumlah})</option>)}
          </select>
        </label>
      </div>
      {err && <p className="error">{err}</p>}
      <Pager page={page} total={total} size={size} onPage={setPage} />
      <Editor cells={cells} setCells={setCells} save={save} />
      <Pager page={page} total={total} size={size} onPage={setPage} />
    </>
  );
}

function Konten({ lang }: { lang: string }) {
  const [tables, setTables] = useState<{ tabel: string; label: string }[]>([]);
  const [tabel, setTabel] = useState('doa');
  const [q, setQ] = useState('');
  const [query, setQuery] = useState('');
  const [page, setPage] = useState(1);
  const [total, setTotal] = useState(0);
  const [cells, setCells] = useState<Cell[]>([]);
  const [err, setErr] = useState('');
  const size = 10;
  useEffect(() => { get<any[]>('/cms/terjemahan/konten').then(setTables).catch((e) => setErr(errText(e))); }, []);
  useEffect(() => { setPage(1); }, [tabel, lang, query]);
  useEffect(() => {
    setErr('');
    get<any>(`/cms/terjemahan/konten/${tabel}?lang=${lang}&page=${page}&size=${size}&q=${encodeURIComponent(query)}`).then((r) => {
      setTotal(r.total);
      setCells(r.items.flatMap((it: any) => it.fields.map((f: any) => ({
        id: `${it.id}|${f.field}`, title: `#${it.id}`, label: f.field, base: f.base, text: f.text ?? '', orig: f.text ?? '',
      }))));
    }).catch((e) => setErr(errText(e)));
  }, [tabel, lang, page, query]);
  const save: Saver = async (cs) => {
    await put(`/cms/terjemahan/konten/${tabel}`, {
      lang, items: cs.map((c) => { const [id, field] = c.id.split('|'); return { id: Number(id), field, text: c.text }; }),
    });
  };
  return (
    <>
      <form className="row" onSubmit={(e) => { e.preventDefault(); setQuery(q); }}>
        <label>Jenis
          <select value={tabel} onChange={(e) => { setTabel(e.target.value); setQ(''); setQuery(''); }}>
            {tables.map((t) => <option key={t.tabel} value={t.tabel}>{t.label}</option>)}
          </select>
        </label>
        <label className="grow">Cari judul
          <input value={q} onChange={(e) => setQ(e.target.value)} />
        </label>
        <button>Cari</button>
      </form>
      {err && <p className="error">{err}</p>}
      <Pager page={page} total={total} size={size} onPage={setPage} />
      <Editor cells={cells} setCells={setCells} save={save} />
      <Pager page={page} total={total} size={size} onPage={setPage} />
    </>
  );
}

type KisahRow = {
  id: number; slug: string; base_judul: string; base_ringkasan: string; base_isi: string; base_rujukan: string;
  judul: string | null; ringkasan: string | null; isi: string | null; rujukan: string | null;
};
function Kisah({ lang }: { lang: string }) {
  const [rows, setRows] = useState<KisahRow[]>([]);
  const [id, setId] = useState<number | null>(null);
  const [f, setF] = useState({ judul: '', ringkasan: '', isi: '', rujukan: '' });
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const load = useCallback(() => get<KisahRow[]>(`/cms/terjemahan/kisah?lang=${lang}`).then(setRows).catch((e) => setMsg({ ok: false, t: errText(e) })), [lang]);
  useEffect(() => { load(); }, [load]);
  const cur = rows.find((r) => r.id === id);
  useEffect(() => {
    setF({ judul: cur?.judul ?? '', ringkasan: cur?.ringkasan ?? '', isi: cur?.isi ?? '', rujukan: cur?.rujukan ?? '' });
    setMsg(null);
  }, [id, cur?.judul]); // eslint-disable-line react-hooks/exhaustive-deps
  const save = async () => {
    try { await put(`/cms/terjemahan/kisah/${id}/${lang}`, f); await load(); setMsg({ ok: true, t: 'Tersimpan' }); }
    catch (e) { setMsg({ ok: false, t: errText(e) }); }
  };
  const fields: [keyof typeof f, keyof KisahRow, string][] = [
    ['judul', 'base_judul', 'Judul'], ['ringkasan', 'base_ringkasan', 'Ringkasan'], ['isi', 'base_isi', 'Isi'], ['rujukan', 'base_rujukan', 'Rujukan'],
  ];
  return (
    <>
      <div className="row">
        <label className="grow">Kisah
          <select value={id ?? ''} onChange={(e) => setId(e.target.value ? Number(e.target.value) : null)}>
            <option value="">— pilih —</option>
            {rows.map((r) => <option key={r.id} value={r.id}>{r.judul ? '✓ ' : ''}{r.base_judul || r.slug}</option>)}
          </select>
        </label>
      </div>
      {cur && (
        <div className="items">
          {fields.map(([k, b, label]) => (
            <div key={k} className="item card">
              <div><div className="muted"><b>{label}</b> (Indonesia)</div><div className="base">{String(cur[b] ?? '')}</div></div>
              <textarea rows={k === 'isi' ? 12 : 3} value={f[k]} placeholder={label} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
            </div>
          ))}
          <div className="sticky">
            <button className="primary" onClick={save}>Simpan</button>
            <span className="muted">Judul wajib; kosongkan semua kolom untuk menghapus terjemahan.</span>
            {msg && <span className={msg.ok ? 'ok' : 'error'}>{msg.t}</span>}
          </div>
        </div>
      )}
    </>
  );
}

export default function Translations() {
  const [kind, setKind] = useState<Kind>('ayat');
  const [langs, setLangs] = useState<Lang[]>([]);
  const [lang, setLang] = useState('en');
  const [newLang, setNewLang] = useState('');
  const [err, setErr] = useState('');
  useEffect(() => { get<Lang[]>('/cms/terjemahan/languages').then(setLangs).catch((e) => setErr(errText(e))); }, []);
  const all = langs.some((l) => l.lang === lang) ? langs : [...langs, { lang, total: 0 }];
  const addLang = (e: React.FormEvent) => {
    e.preventDefault();
    const l = newLang.trim().toLowerCase();
    if (!/^[a-z]{2,3}(-[a-z0-9]{2,8})?$/.test(l) || l === 'id') return setErr('Kode bahasa tidak valid (contoh: en, zh, ja, ar, fr, zh-cn). Indonesia adalah bahasa dasar.');
    setErr(''); setLang(l); setNewLang('');
  };
  return (
    <div>
      <div className="row card">
        <label>Bahasa tujuan
          <select value={lang} onChange={(e) => setLang(e.target.value)}>
            {all.map((l) => <option key={l.lang} value={l.lang}>{l.lang} ({l.total})</option>)}
          </select>
        </label>
        <form className="row" onSubmit={addLang}>
          <label>Bahasa baru (kode ISO)
            <input value={newLang} onChange={(e) => setNewLang(e.target.value)} placeholder="mis. ja" />
          </label>
          <button>Tambah</button>
        </form>
        <span className="muted grow">Bahasa baru langsung dipakai app begitu ada terjemahannya (selebihnya fallback Indonesia).</span>
      </div>
      {err && <p className="error">{err}</p>}
      <div className="tabs">
        {KINDS.map((k) => <button key={k.id} className={kind === k.id ? 'on' : ''} onClick={() => setKind(k.id)}>{k.label}</button>)}
      </div>
      {kind === 'ayat' && <Ayat lang={lang} />}
      {kind === 'hadits' && <Hadits lang={lang} />}
      {kind === 'konten' && <Konten lang={lang} />}
      {kind === 'kisah' && <Kisah lang={lang} />}
    </div>
  );
}
