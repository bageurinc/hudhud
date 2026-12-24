import { useState } from 'react';
import { DEFAULT_API, ApiError, getSession, request, setSession } from './api';
import MushafEditor from './pages/MushafEditor';
import Translations from './pages/Translations';
import DataBrowser from './pages/DataBrowser';
import Tajwid from './pages/Tajwid';

type Tab = 'mushaf' | 'terjemahan' | 'tajwid' | 'data';

function Login({ onDone }: { onDone: () => void }) {
  const [api, setApi] = useState(getSession()?.api ?? DEFAULT_API);
  const [token, setToken] = useState('');
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setErr('');
    const s = { api: api.trim(), token: token.trim() };
    try {
      await request('/cms/terjemahan/languages', { s });
      setSession(s);
      onDone();
    } catch (x) {
      setErr(x instanceof ApiError && x.status === 401 ? 'Token ditolak' : (x as Error).message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <form className="login card" onSubmit={submit}>
      <h1>Hudhud CMS</h1>
      <label>
        API
        <input value={api} onChange={(e) => setApi(e.target.value)} required />
      </label>
      <label>
        Token admin
        <input type="password" value={token} onChange={(e) => setToken(e.target.value)} autoFocus required />
      </label>
      {err && <p className="error">{err}</p>}
      <button className="primary" disabled={busy}>{busy ? 'Memeriksa…' : 'Masuk'}</button>
    </form>
  );
}

export default function App() {
  const [authed, setAuthed] = useState(!!getSession());
  const [tab, setTab] = useState<Tab>((location.hash.slice(1) as Tab) || 'mushaf');

  if (!authed) return <Login onDone={() => setAuthed(true)} />;
  const go = (t: Tab) => {
    setTab(t);
    location.hash = t;
  };
  return (
    <div className="shell">
      <header>
        <strong>Hudhud CMS</strong>
        <nav>
          <button className={tab === 'mushaf' ? 'on' : ''} onClick={() => go('mushaf')}>Koordinat Mushaf</button>
          <button className={tab === 'terjemahan' ? 'on' : ''} onClick={() => go('terjemahan')}>Terjemahan</button>
          <button className={tab === 'tajwid' ? 'on' : ''} onClick={() => go('tajwid')}>Tajwid</button>
          <button className={tab === 'data' ? 'on' : ''} onClick={() => go('data')}>Semua data</button>
        </nav>
        <button className="link" onClick={() => { setSession(null); setAuthed(false); }}>Keluar</button>
      </header>
      <main>{tab === 'mushaf' ? <MushafEditor /> : tab === 'terjemahan' ? <Translations /> : tab === 'tajwid' ? <Tajwid /> : <DataBrowser />}</main>
    </div>
  );
}
