import { afterEach, expect, it, vi } from 'vitest';
import app from '../src/index';

afterEach(() => vi.unstubAllGlobals());

it('masjid/nearby memakai cermin yang berhasil dan menormalkan hasil', async () => {
  vi.stubGlobal('fetch', async (url: string) => {
    if (!String(url).startsWith('https://overpass-api.de')) throw new Error('penuh');
    return new Response(
      JSON.stringify({
        elements: [
          { type: 'node', id: 1, lat: -6.59, lon: 106.79, tags: { name: 'Masjid A', 'addr:street': 'Jl. X', 'addr:city': 'Bogor' } },
          { type: 'way', id: 2, center: { lat: -6.6, lon: 106.8 }, tags: {} },
        ],
      }),
      { headers: { 'content-type': 'application/json' } }
    );
  });
  const res = await app.request('https://api.test/api/v1/masjid/nearby?lat=-6.5944&lng=106.7892&radius=3000', {}, {});
  expect(res.status).toBe(200);
  const body: any = await res.json();
  expect(body.data).toEqual([
    { id: '1', name: 'Masjid A', lat: -6.59, lon: 106.79, address: 'Jl. X, Bogor' },
    { id: '2', name: '', lat: -6.6, lon: 106.8, address: null },
  ]);
});

it('masjid/nearby menolak koordinat tidak valid dan 502 bila semua cermin gagal', async () => {
  expect((await app.request('https://api.test/api/v1/masjid/nearby?lat=x&lng=1', {}, {})).status).toBe(400);
  vi.stubGlobal('fetch', async () => {
    throw new Error('penuh');
  });
  expect((await app.request('https://api.test/api/v1/masjid/nearby?lat=-6.2&lng=106.8', {}, {})).status).toBe(502);
});
