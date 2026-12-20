import { beforeEach, describe, expect, it } from 'vitest';
import { sign } from 'hono/jwt';
import app from '../src/index';
import { calculatePrayerTimes, guessTimeZone } from '../src/helpers/prayertimes';
import { createD1 } from './d1';

const SECRET = 'test-secret';
let env: any;
const req = (path: string, init: RequestInit = {}) => app.request(`http://w/api/v1${path}`, init, env);
const bearer = async (id: number) => ({
  headers: { Authorization: `Bearer ${await sign({ sub: String(id), exp: Math.floor(Date.now() / 1000) + 600 }, SECRET)}` },
});

beforeEach(() => {
  env = { DB: createD1(), JWT_SECRET: SECRET };
});

describe('notif', () => {
  beforeEach(async () => {
    await env.DB.prepare(
      `INSERT INTO notifikasi (id, judul, pesan, user_id) VALUES
        (1, 'Siaran', 'untuk semua', NULL),
        (2, 'Milik 7', 'pribadi', 7),
        (3, 'Transaksi Berhasil', 'legacy', 0)`
    ).run();
  });

  it('tamu hanya melihat siaran', async () => {
    const body: any = await (await req('/notif/7')).json();
    expect(body.data.map((n: any) => n.id)).toEqual([1]);
  });

  it('pengguna melihat siaran + miliknya, bukan milik orang lain', async () => {
    const mine: any = await (await req('/notif/0', await bearer(7))).json();
    expect(mine.data.map((n: any) => n.id)).toEqual([2, 1]);
    const other: any = await (await req('/notif/7', await bearer(8))).json();
    expect(other.data.map((n: any) => n.id)).toEqual([1]);
  });

  it('detail milik orang lain 404', async () => {
    expect((await req('/notif/detail/2', await bearer(8))).status).toBe(404);
    expect((await req('/notif/detail/2', await bearer(7))).status).toBe(200);
    expect((await req('/notif/detail/3')).status).toBe(404);
  });

  it('migrasi menyembunyikan notifikasi transaksi lama', async () => {
    const db = createD1();
    // Migrasi sudah jalan; baris lama yang ditambahkan sebelum migrasi diuji lewat UPDATE yang sama.
    await db.prepare("INSERT INTO notifikasi (judul, pesan) VALUES ('Transaksi Berhasil', 'x')").run();
    await db.prepare("UPDATE notifikasi SET user_id = 0 WHERE judul = 'Transaksi Berhasil'").run();
    env.DB = db;
    const body: any = await (await req('/notif/1')).json();
    expect(body.data).toEqual([]);
  });
});

describe('waktusolat', () => {
  it('Jakarta 20 Des 2026: Ashar sore, bukan malam', () => {
    const t = calculatePrayerTimes(2026, 12, 20, -6.2088, 106.8456, 'Asia/Jakarta');
    expect(t.dhuhr).toBe('11:52');
    expect(t.asr).toBe('15:18');
    expect(t.maghrib).toBe('18:05');
    expect(t.isha).toBe('19:22');
  });

  it('zona waktu Indonesia ditebak dari bujur', () => {
    expect(guessTimeZone(-6.2, 106.8)).toBe('Asia/Jakarta');
    expect(guessTimeZone(-8.65, 115.2)).toBe('Asia/Makassar');
    expect(guessTimeZone(-2.5, 140.7)).toBe('Asia/Jayapura');
    expect(guessTimeZone(51.5, -0.1)).toBe('UTC');
  });

  it('Bali tanpa tz memakai WITA', async () => {
    const body: any = await (await req('/waktusolat?latitude=-8.65&longitude=115.2')).json();
    expect(body.data.timezone).toBe('Asia/Makassar');
    expect(body.data.asr > '15:00' && body.data.asr < '16:30').toBe(true);
  });

  it('kalender memakai month/year dari query', async () => {
    const body: any = await (await req('/waktusolat/kalender?latitude=-6.2&longitude=106.8&tz=Asia/Jakarta&month=2&year=2028')).json();
    expect(body.data).toHaveLength(29);
    expect(body.data[0].slice(0, 3)).toEqual(['1', '01 Feb', 'Selasa']);
  });

  it('koordinat tidak valid 422', async () => {
    expect((await req('/waktusolat?latitude=abc')).status).toBe(422);
  });
});
