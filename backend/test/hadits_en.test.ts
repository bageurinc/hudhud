import { describe, expect, it } from 'vitest';
import app from '../src/index';
import { createD1 } from './d1';

describe('hadits ?lang=en', () => {
  it('detail dan cari memakai terjemahan Inggris bila ada, kalau tidak Indonesia', async () => {
    const env: any = { DB: createD1(), JWT_SECRET: 'x' };
    await env.DB.prepare(
      `INSERT INTO hadits_konten (namaTabel, NoHdt, Isi_Arab, Isi_Indonesia) VALUES
        ('arbain', 16, 'ar', 'Janganlah engkau marah'), ('bukhari', 1, 'ar', 'Hanya dengan niat')`
    ).run();
    const get = async (p: string) => (await app.request(`http://w/api/v1${p}`, {}, env)).json() as Promise<any>;
    expect((await get('/hadits/detail/arbain')).data[0].Isi_Indonesia).toBe('Janganlah engkau marah');
    expect((await get('/hadits/detail/arbain?lang=en')).data[0].Isi_Indonesia).toMatch(/Do not become angry/);
    expect((await get('/hadits/detail/bukhari?lang=en')).data[0].Isi_Indonesia).toBe('Hanya dengan niat');
    expect((await get('/hadits/detail/arbain?lang=en')).data[0].bahasa).toBe('en');
    expect((await get('/hadits/detail/bukhari?lang=en')).data[0].bahasa).toBe('id');
    expect((await get('/hadits/detail/arbain')).data[0].bahasa).toBeUndefined();
    expect((await get('/hadits/search?q=become%20angry&lang=en')).data).toHaveLength(1);
    expect((await get('/hadits/search?q=become%20angry')).data).toHaveLength(0);
  });
});
