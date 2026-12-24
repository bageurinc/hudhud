import { describe, expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';
import { dayNumber, urutanPutar } from '../src/routes/kuis';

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

  it('bank >= 150 soal lengkap dengan terjemahan Inggris dan valid', async () => {
    const db = env.DB;
    const { results } = await db.prepare('SELECT id, kategori, pertanyaan, opsi, benar, penjelasan FROM kuis_soal').all();
    expect(results.length).toBeGreaterThanOrEqual(150);
    const seen = new Set<string>();
    for (const r of results as any[]) {
      const o = JSON.parse(r.opsi);
      expect(o).toHaveLength(4);
      expect(new Set(o).size).toBe(4);
      expect(r.benar).toBeGreaterThanOrEqual(0);
      expect(r.benar).toBeLessThan(4);
      expect(r.penjelasan.length).toBeGreaterThan(0);
      expect(seen.has(r.pertanyaan)).toBe(false);
      seen.add(r.pertanyaan);
    }
    const en = await db.prepare("SELECT ref_id, field, isi FROM konten_terjemahan WHERE tabel='kuis_soal' AND lang='en'").all();
    const by = new Map<number, Record<string, string>>();
    for (const r of en.results as any[]) by.set(r.ref_id, { ...(by.get(r.ref_id) || {}), [r.field]: r.isi });
    for (const r of results as any[]) {
      const e = by.get(r.id)!;
      expect(e?.pertanyaan, `en pertanyaan ${r.id}`).toBeTruthy();
      expect(e.penjelasan, `en penjelasan ${r.id}`).toBeTruthy();
      expect(JSON.parse(e.opsi), `en opsi ${r.id}`).toHaveLength(4);
    }
  });

  it('30 hari berturut-turut: 5 soal per hari, tanpa pengulangan, kategori bervariasi', async () => {
    const ids = new Set<number>();
    for (let d = 0; d < 30; d++) {
      const date = new Date(Date.UTC(2026, 11, 24 + d)).toISOString().slice(0, 10);
      const data = (await get(`/kuis/harian?date=${date}`)).data;
      expect(data).toHaveLength(5);
      expect(new Set(data.map((x: any) => x.kategori)).size).toBeGreaterThanOrEqual(4);
      for (const x of data) { expect(ids.has(x.id), `soal ${x.id} berulang di ${date}`).toBe(false); ids.add(x.id); }
    }
    expect(ids.size).toBe(150);
  });

  it('urutanPutar menyebar kategori merata', () => {
    const o = urutanPutar([
      { id: 1, kategori: 'a' }, { id: 2, kategori: 'a' }, { id: 3, kategori: 'b' }, { id: 4, kategori: 'b' }, { id: 5, kategori: 'c' },
    ]);
    expect(o.map((x) => x.id)).toEqual([1, 3, 5, 2, 4]);
  });

  it('tanggal tidak sah ditolak', async () => {
    expect(dayNumber('2026-02-31')).toBeNull();
    const r = await app.request('http://w/api/v1/kuis/harian?date=abc', {}, env);
    expect(r.status).toBe(400);
  });
});
