import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';

const masjid = new Hono<{ Bindings: Env }>();

// Server Overpass publik sering penuh; Worker mencoba beberapa cermin sekaligus
// dan menyimpan hasilnya di cache edge supaya aplikasi tidak menunggu.
const MIRRORS = [
  'https://overpass.openstreetmap.fr/api/interpreter',
  'https://overpass-api.de/api/interpreter',
  'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
];
const CACHE_CONTROL = 'public, max-age=21600, s-maxage=86400';

type Item = { id: string; name: string; lat: number; lon: number; address: string | null };

const overpass = async (query: string): Promise<any> => {
  const attempt = async (url: string) => {
    const res = await fetch(`${url}?data=${encodeURIComponent(query)}`, {
      headers: { 'User-Agent': 'HudhudApp/1.0' },
      signal: AbortSignal.timeout(14000),
    });
    const ct = res.headers.get('content-type') ?? '';
    if (!res.ok || !ct.includes('json')) throw new Error(`${url} ${res.status}`);
    return res.json();
  };
  return Promise.any(MIRRORS.map(attempt));
};

// GET /api/v1/masjid/nearby?lat=&lng=&radius=
masjid.get('/nearby', async (c) => {
  const lat = Number(c.req.query('lat'));
  const lng = Number(c.req.query('lng'));
  const radius = Math.min(Math.max(Number(c.req.query('radius')) || 3000, 500), 10000);
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) {
    return apiResponse(c, 400, false, 'lat dan lng wajib valid');
  }
  // Bulatkan ke ~1 km agar permintaan berdekatan memakai cache yang sama;
  // radius diperlebar 1,1 km, aplikasi menyaring lagi dengan jarak sebenarnya.
  const clat = Math.round(lat * 100) / 100;
  const clng = Math.round(lng * 100) / 100;
  const r = radius + 1100;

  const cache: Cache | undefined = (globalThis as any).caches?.default;
  const key = new Request(`https://cache.hudhud/masjid/${clat}/${clng}/${radius}`);
  if (cache) {
    const hit = await cache.match(key);
    if (hit) return new Response(hit.body, hit);
  }

  const q = `[out:json][timeout:20];(node["amenity"="place_of_worship"]["religion"="muslim"](around:${r},${clat},${clng});way["amenity"="place_of_worship"]["religion"="muslim"](around:${r},${clat},${clng}););out center;`;
  let data: any;
  try {
    data = await overpass(q);
  } catch {
    return apiResponse(c, 502, false, 'Data masjid belum bisa diambil, coba lagi sebentar');
  }

  const items: Item[] = [];
  for (const e of data?.elements ?? []) {
    const la = e.type === 'node' ? e.lat : e.center?.lat;
    const lo = e.type === 'node' ? e.lon : e.center?.lon;
    if (typeof la !== 'number' || typeof lo !== 'number') continue;
    const t = e.tags ?? {};
    const name = String(t.name ?? t['name:id'] ?? t.description ?? '').trim();
    const street = t['addr:street'];
    const city = t['addr:city'] ?? t['addr:suburb'];
    items.push({
      id: String(e.id),
      name,
      lat: la,
      lon: lo,
      address: street && city ? `${street}, ${city}` : (street ?? city ?? null),
    });
  }

  const res = apiResponse(c, 200, true, 'Success', items);
  res.headers.set('Cache-Control', CACHE_CONTROL);
  if (cache) {
    const put = cache.put(key, res.clone());
    try {
      c.executionCtx.waitUntil(put);
    } catch {
      await put;
    }
  }
  return res;
});

export default masjid;
