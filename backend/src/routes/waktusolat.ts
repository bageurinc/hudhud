import { Context, Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import {
  calculatePrayerTimes,
  DEFAULT_LAT,
  DEFAULT_LNG,
  guessTimeZone,
  isTimeZone,
  localDate,
} from '../helpers/prayertimes';

const waktusolat = new Hono<{ Bindings: Env }>();

/** latitude/longitude/tz dari query; tz = nama IANA (mis. Asia/Makassar), opsional. */
const location = (c: Context) => {
  const num = (v: string | undefined, def: number) => (v === undefined || v === '' ? def : Number(v));
  const lat = num(c.req.query('latitude'), DEFAULT_LAT);
  const lng = num(c.req.query('longitude'), DEFAULT_LNG);
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) return null;
  const tzParam = c.req.query('tz') ?? '';
  const tz = tzParam && isTimeZone(tzParam) ? tzParam : guessTimeZone(lat, lng);
  return { lat, lng, tz };
};

// GET /api/v1/waktusolat?latitude=&longitude=&tz= — jadwal hari ini (tanggal lokal).
waktusolat.get('/', (c) => {
  const loc = location(c);
  if (!loc) return apiResponse(c, 422, false, 'Koordinat tidak valid', null);
  const d = localDate(new Date(), loc.tz);
  const times = calculatePrayerTimes(d.year, d.month, d.day, loc.lat, loc.lng, loc.tz);
  return apiResponse(c, 200, true, 'Success', {
    ...times,
    tanggal: `${d.year}-${String(d.month).padStart(2, '0')}-${String(d.day).padStart(2, '0')}`,
    timezone: loc.tz,
  });
});

const DAY_NAMES = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
const MONTH_NAMES = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

// GET /api/v1/waktusolat/kalender?latitude=&longitude=&tz=&month=&year=
// Satu baris per hari: [tanggal, "dd Bln", hari, imsak, maghrib].
waktusolat.get('/kalender', (c) => {
  const loc = location(c);
  if (!loc) return apiResponse(c, 422, false, 'Koordinat tidak valid', null);
  const today = localDate(new Date(), loc.tz);
  const month = Number(c.req.query('month') ?? today.month);
  const year = Number(c.req.query('year') ?? today.year);
  if (!Number.isInteger(month) || month < 1 || month > 12 || !Number.isInteger(year) || year < 1900 || year > 2200) {
    return apiResponse(c, 422, false, 'Bulan/tahun tidak valid', null);
  }
  const days = new Date(Date.UTC(year, month, 0)).getUTCDate();
  const data: string[][] = [];
  for (let i = 1; i <= days; i++) {
    const t = calculatePrayerTimes(year, month, i, loc.lat, loc.lng, loc.tz);
    data.push([
      String(i),
      `${String(i).padStart(2, '0')} ${MONTH_NAMES[month - 1]}`,
      DAY_NAMES[new Date(Date.UTC(year, month - 1, i)).getUTCDay()],
      t.imsak,
      t.maghrib,
    ]);
  }
  return apiResponse(c, 200, true, 'Success', data);
});

export default waktusolat;
