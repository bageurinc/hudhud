import { describe, expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';
import { dayNumber } from '../src/routes/kuis';

describe('kuis harian', () => {
  const env: any = { DB: createD1(), JWT_SECRET: 'x' };
  const get = async (p: string) => (await app.request(`http://w/api/v1${p}`, {}, env)).json() as Promise<any>;

  it('5 soal per hari, sama untuk tanggal sama, berbeda di hari lain', async () => {
    const a = (await get('/kuis/harian?date=2026-12-24')).data;
    const b = (await get('/kuis/harian?date=2026-12-24')).data;
    const c = (await get('/kuis/harian?date=2026-12-25')).data;
    expect(a).toHaveLength(5);
    expect(a.map((x: any) => x.id)).toEqual(b.map((x: any) => x.id));
    expect(a.map((x: any) => x.id)).not.toEqual(c.map((x: any) => x.id));
    expect(Array.isArray(a[0].opsi)).toBe(true);
    expect(a[0].opsi.length).toBe(4);
    for (const q of a) expect(q.benar).toBeLessThan(q.opsi.length);
  });

  it('Inggris dari konten_terjemahan, bahasa lain jatuh ke Indonesia', async () => {
    const id = (await get('/kuis/harian?date=2026-12-24')).data;
    const en = (await get('/kuis/harian?date=2026-12-24&lang=en')).data;
    expect(en[0].bahasa).toBe('en');
    expect(en[0].pertanyaan).not.toBe(id[0].pertanyaan);
    expect(en[0].opsi).toHaveLength(4);
    expect((await get('/kuis/harian?date=2026-12-24&lang=zh')).data[0].bahasa).toBe('id');
  });

  it('tanggal tidak sah ditolak', async () => {
    expect(dayNumber('2026-02-31')).toBeNull();
    const r = await app.request('http://w/api/v1/kuis/harian?date=abc', {}, env);
    expect(r.status).toBe(400);
  });
});
