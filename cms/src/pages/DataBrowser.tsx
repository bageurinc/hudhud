import { useCallback, useEffect, useMemo, useState } from 'react';
import { errText, get, post, put, request } from '../api';

type TableInfo = { table: string; group: string; readOnly: boolean; rows: number };
type Column = { name: string; type: string; kind: 'int' | 'real' | 'text'; required: boolean; pk: boolean; auto: boolean; default: string | null };
type Schema = { table: string; readOnly: boolean; hasPk: boolean; columns: Column[] };
type RowItem = { row: Record<string, any>; truncated: string[] };
type Page = { total: number; page: number; size: number; items: RowItem[] };

const keyOf = (schema: Schema, row: Record<string, any>) =>
  schema.hasPk ? Object.fromEntries(schema.columns.filter((c) => c.pk).map((c) => [c.name, row[c.name]])) : { _rowid: row._rowid };

function RowForm({ schema, initial, onClose, onSaved }: {
  schema: Schema; initial: Record<string, any> | null; onClose: () => void; onSaved: () => void;
}) {
  const [vals, setVals] = useState<Record<string, string>>(() =>
    Object.fromEntries(schema.columns.map((c) => [c.name, initial?.[c.name] == null ? '' : String(initial[c.name])])));
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const editing = !!initial;
  const key = initial ? keyOf(schema, initial) : null;

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const values: Record<string, unknown> = {};
    for (const c of schema.columns) {
      const v = vals[c.name];
      if (editing && c.pk && c.auto) continue;
      if (!editing && c.auto && v === '') continue;
      if (v === '' && !c.required && c.kind === 'text') values[c.name] = null;
      else values[c.name] = c.kind === 'text' ? v : v === '' ? null : Number(v);
    }
    setBusy(true); setErr('');
    try {
      if (editing) await put(`/cms/data/tables/${schema.table}/rows`, { key, values });
      else await post(`/cms/data/tables/${schema.table}/rows`, { values });
      onSaved();
    } catch (x) { setErr(errText(x)); } finally { setBusy(false); }
  };

  return (
    <div className="modal" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <form className="card dialog" onSubmit={submit}>
        <h3>{editing ? 'Edit baris' : 'Tambah baris'} · {schema.table}</h3>
        <div className="fields">
          {schema.columns.map((c) => {
            const locked = editing && c.pk && c.auto;
            const long = c.kind === 'text' && !c.pk && !/^(lang|locale|slug|mode|status|nama|judul|icon|waktu|kategori|tabel|field|ref|label)$/.test(c.name);
            return (
              <label key={c.name} className={long ? 'wide' : ''}>
                <span>{c.name} <i className="muted">{c.type || 'TEXT'}{c.pk ? ' · kunci' : ''}{c.required ? ' · wajib' : ''}{c.auto && !editing ? ' · otomatis' : ''}</i></span>
                {long
                  ? <textarea rows={vals[c.name].length > 300 ? 10 : 3} value={vals[c.name]} onChange={(e) => setVals({ ...vals, [c.name]: e.target.value })} />
                  : <input type={c.kind === 'text' ? 'text' : 'number'} step={c.kind === 'real' ? 'any' : 1} value={vals[c.name]} disabled={locked}
                      placeholder={c.auto && !editing ? '(otomatis)' : c.default ? `default ${c.default}` : ''}
                      onChange={(e) => setVals({ ...vals, [c.name]: e.target.value })} />}
              </label>
            );
          })}
        </div>
        {err && <p className="error">{err}</p>}
        <div className="row">
          <button className="primary" disabled={busy}>{busy ? 'Menyimpan…' : 'Simpan'}</button>
          <button type="button" onClick={onClose}>Batal</button>
        </div>
      </form>
    </div>
  );
}

export default function DataBrowser() {
  const [tables, setTables] = useState<TableInfo[]>([]);
  const [table, setTable] = useState<string>(() => localStorage.getItem('cms_table') || 'doa');
  const [schema, setSchema] = useState<Schema | null>(null);
  const [data, setData] = useState<Page | null>(null);
  const [page, setPage] = useState(1);
  const [size, setSize] = useState(25);
  const [q, setQ] = useState('');
  const [query, setQuery] = useState('');
  const [sort, setSort] = useState<{ col: string; order: 'asc' | 'desc' } | null>(null);
  const [fCol, setFCol] = useState('');
  const [fVal, setFVal] = useState('');
  const [filter, setFilter] = useState<{ col: string; val: string } | null>(null);
  const [options, setOptions] = useState<unknown[]>([]);
  const [form, setForm] = useState<{ row: Record<string, any> | null } | null>(null);
  const [err, setErr] = useState('');
  const [msg, setMsg] = useState('');

  const loadTables = useCallback(() => get<TableInfo[]>('/cms/data/tables').then(setTables).catch((e) => setErr(errText(e))), []);
  useEffect(() => { loadTables(); }, [loadTables]);

  useEffect(() => {
    localStorage.setItem('cms_table', table);
    setSchema(null); setData(null); setPage(1); setQ(''); setQuery(''); setSort(null); setFCol(''); setFVal(''); setFilter(null); setMsg('');
    get<Schema>(`/cms/data/tables/${table}/schema`).then(setSchema).catch((e) => setErr(errText(e)));
  }, [table]);

  const load = useCallback(() => {
    if (!schema) return;
    const p = new URLSearchParams({ page: String(page), size: String(size) });
    if (query) p.set('q', query);
    if (sort) { p.set('sort', sort.col); p.set('order', sort.order); }
    if (filter) p.set(`f.${filter.col}`, filter.val);
    setErr('');
    get<Page>(`/cms/data/tables/${table}/rows?${p}`).then(setData).catch((e) => setErr(errText(e)));
  }, [schema, table, page, size, query, sort, filter]);
  useEffect(load, [load]);

  useEffect(() => {
    setOptions([]);
    if (!fCol) return;
    get<unknown[]>(`/cms/data/tables/${table}/distinct?col=${encodeURIComponent(fCol)}`).then(setOptions).catch(() => {});
  }, [fCol, table]);

  const groups = useMemo(() => {
    const m = new Map<string, TableInfo[]>();
    for (const t of tables) m.set(t.group, [...(m.get(t.group) ?? []), t]);
    return [...m.entries()];
  }, [tables]);

  const open = async (item: RowItem) => {
    if (!schema) return;
    try {
      const full = await post<Record<string, any>>(`/cms/data/tables/${table}/row`, { key: keyOf(schema, item.row) });
      setForm({ row: schema.hasPk ? full : { ...full, _rowid: item.row._rowid } });
    } catch (e) { setErr(errText(e)); }
  };
  const removeReal = async (item: RowItem) => {
    if (!schema) return;
    const key = keyOf(schema, item.row);
    if (!confirm(`Hapus baris ${JSON.stringify(key)} dari ${table}?\nIni tidak bisa dibatalkan.`)) return;
    try {
      await request(`/cms/data/tables/${table}/rows`, { method: 'DELETE', json: { key } });
      setMsg('Baris dihapus'); load(); loadTables();
    } catch (e) { setErr(errText(e)); }
  };

  const info = tables.find((t) => t.table === table);
  const last = data ? Math.max(1, Math.ceil(data.total / data.size)) : 1;
  const sortBy = (col: string) => { setPage(1); setSort(sort?.col === col ? { col, order: sort.order === 'asc' ? 'desc' : 'asc' } : { col, order: 'asc' }); };

  return (
    <div className="data">
      <aside className="card">
        {groups.map(([g, ts]) => (
          <div key={g}>
            <div className="grp">{g}</div>
            {ts.map((t) => (
              <button key={t.table} className={`tbl ${t.table === table ? 'on' : ''}`} onClick={() => setTable(t.table)}>
                <span>{t.table}{t.readOnly ? ' 🔒' : ''}</span><span className="muted">{t.rows}</span>
              </button>
            ))}
          </div>
        ))}
      </aside>

      <section>
        <div className="row card">
          <strong style={{ fontSize: 16 }}>{table}</strong>
          {info?.readOnly && <span className="muted">baca-saja (data akun/progres pengguna)</span>}
          <form className="row grow" onSubmit={(e) => { e.preventDefault(); setPage(1); setQuery(q); }}>
            <label className="grow">Cari (semua kolom teks)<input value={q} onChange={(e) => setQ(e.target.value)} /></label>
            <button>Cari</button>
          </form>
          <form className="row" onSubmit={(e) => { e.preventDefault(); setPage(1); setFilter(fCol && fVal ? { col: fCol, val: fVal } : null); }}>
            <label>Filter kolom
              <select value={fCol} onChange={(e) => { setFCol(e.target.value); setFVal(''); setFilter(null); }}>
                <option value="">—</option>
                {schema?.columns.map((c) => <option key={c.name} value={c.name}>{c.name}</option>)}
              </select>
            </label>
            <label>sama dengan
              <input list="opts" value={fVal} onChange={(e) => setFVal(e.target.value)} disabled={!fCol} />
              <datalist id="opts">{options.map((o) => <option key={String(o)} value={String(o)} />)}</datalist>
            </label>
            <button disabled={!fCol}>Terapkan</button>
          </form>
          {!info?.readOnly && schema && <button className="primary" onClick={() => setForm({ row: null })}>+ Tambah</button>}
        </div>
        {err && <p className="error">{err}</p>}
        {msg && <p className="ok">{msg}</p>}

        <div className="gridwrap card">
          {schema && data ? (
            <table className="grid">
              <thead>
                <tr>
                  {!info?.readOnly && <th />}
                  {schema.columns.map((c) => (
                    <th key={c.name} onClick={() => sortBy(c.name)} title={`${c.type}${c.pk ? ' · kunci' : ''}`}>
                      {c.name}{c.pk ? ' 🔑' : ''}{sort?.col === c.name ? (sort.order === 'asc' ? ' ▲' : ' ▼') : ''}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {data.items.map((it, i) => (
                  <tr key={i}>
                    {!info?.readOnly && (
                      <td className="act">
                        <button onClick={() => open(it)}>Edit</button>
                        <button className="danger" onClick={() => removeReal(it)}>Hapus</button>
                      </td>
                    )}
                    {schema.columns.map((c) => <td key={c.name} title={it.row[c.name] == null ? '' : String(it.row[c.name])}>{it.row[c.name] == null ? <i className="muted">null</i> : String(it.row[c.name])}</td>)}
                  </tr>
                ))}
                {data.items.length === 0 && <tr><td colSpan={99} className="muted">Tidak ada baris.</td></tr>}
              </tbody>
            </table>
          ) : <p className="muted">Memuat…</p>}
        </div>

        <div className="row" style={{ marginTop: 10 }}>
          <button onClick={() => setPage(page - 1)} disabled={page <= 1}>‹</button>
          <span>Halaman {page} / {last} <span className="muted">({data?.total ?? 0} baris)</span></span>
          <button onClick={() => setPage(page + 1)} disabled={page >= last}>›</button>
          <label style={{ flex: '0 0 90px' }}>Per halaman
            <select value={size} onChange={(e) => { setSize(Number(e.target.value)); setPage(1); }}>
              {[10, 25, 50, 100].map((n) => <option key={n}>{n}</option>)}
            </select>
          </label>
        </div>
      </section>

      {form && schema && (
        <RowForm schema={schema} initial={form.row} onClose={() => setForm(null)}
          onSaved={() => { setForm(null); setMsg('Tersimpan'); load(); loadTables(); }} />
      )}
    </div>
  );
}
