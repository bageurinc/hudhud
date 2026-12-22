// Disajikan Worker di /fe/cms: API ada di origin yang sama. Saat `npm run dev` pakai Worker produksi.
export const DEFAULT_API = location.pathname.startsWith('/fe/cms')
  ? `${location.origin}/api/v1`
  : 'https://hud2.bageur-inc.workers.dev/api/v1';

export type Session = { api: string; token: string };

const KEY = 'hudhud_cms_session';
export const loadSession = (): Session | null => {
  try {
    const s = JSON.parse(localStorage.getItem(KEY) || 'null');
    return s?.api && s?.token ? s : null;
  } catch {
    return null;
  }
};
export const saveSession = (s: Session | null) =>
  s ? localStorage.setItem(KEY, JSON.stringify(s)) : localStorage.removeItem(KEY);

export class ApiError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

let session: Session | null = loadSession();
export const setSession = (s: Session | null) => {
  session = s;
  saveSession(s);
};
export const getSession = () => session;

export async function request<T = any>(path: string, init: { method?: string; json?: unknown; s?: Session } = {}): Promise<T> {
  const s = init.s ?? session;
  if (!s) throw new ApiError(401, 'Belum masuk');
  let res: Response;
  try {
    res = await fetch(`${s.api.replace(/\/$/, '')}${path}`, {
      method: init.method ?? 'GET',
      headers: { Authorization: `Bearer ${s.token}`, ...(init.json !== undefined ? { 'Content-Type': 'application/json' } : {}) },
      body: init.json !== undefined ? JSON.stringify(init.json) : undefined,
    });
  } catch {
    throw new ApiError(0, 'Tidak bisa terhubung ke server');
  }
  const body = await res.json().catch(() => null);
  if (!res.ok || body?.success === false) throw new ApiError(res.status, body?.message || `Galat HTTP ${res.status}`);
  return body?.data as T;
}

export const get = <T = any>(path: string) => request<T>(path);
export const put = <T = any>(path: string, json: unknown) => request<T>(path, { method: 'PUT', json });
export const post = <T = any>(path: string, json?: unknown) => request<T>(path, { method: 'POST', json });
export const del = <T = any>(path: string) => request<T>(path, { method: 'DELETE' });

export const errText = (e: unknown) => (e instanceof Error ? e.message : String(e));
