// Waktu sholat dengan pustaka adhan (sama dengan app: metode Singapore/MUIS,
// Subuh 20°, Isya 18°, Ashar Syafi'i). Jam ditampilkan di zona waktu lokasi.
import { CalculationMethod, Coordinates, Madhab, PrayerTimes } from 'adhan';

export interface PrayerTimesResult {
  imsak: string;
  fajr: string;
  sunrise: string;
  dhuhr: string;
  asr: string;
  maghrib: string;
  sunset: string;
  isha: string;
}

export const DEFAULT_LAT = -6.382812;
export const DEFAULT_LNG = 106.923023;

/** Zona waktu yang sah menurut Intl (IANA), mis. "Asia/Makassar". */
export const isTimeZone = (tz: string) => {
  try {
    new Intl.DateTimeFormat('en', { timeZone: tz });
    return true;
  } catch {
    return false;
  }
};

/**
 * Zona waktu untuk koordinat bila klien tidak mengirim `tz`:
 * di Indonesia dipilih WIB/WITA/WIT dari bujur, di luar itu UTC+round(bujur/15).
 */
export const guessTimeZone = (lat: number, lng: number) => {
  if (lat >= -11.5 && lat <= 6.5 && lng >= 94.5 && lng <= 141.5) {
    if (lng < 114.5) return 'Asia/Jakarta';
    if (lng < 125.5) return 'Asia/Makassar';
    return 'Asia/Jayapura';
  }
  const off = Math.max(-12, Math.min(14, Math.round(lng / 15)));
  // Nama Etc/GMT memakai tanda terbalik: UTC+7 = Etc/GMT-7.
  return off === 0 ? 'UTC' : `Etc/GMT${off > 0 ? '-' : '+'}${Math.abs(off)}`;
};

/** Tanggal (tahun, bulan 1–12, hari) di zona [tz] untuk instan [now]. */
export const localDate = (now: Date, tz: string) => {
  const parts = new Intl.DateTimeFormat('en-CA', { timeZone: tz, year: 'numeric', month: '2-digit', day: '2-digit' })
    .formatToParts(now);
  const get = (t: string) => Number(parts.find((p) => p.type === t)?.value);
  return { year: get('year'), month: get('month'), day: get('day') };
};

const hhmm = (d: Date, tz: string) =>
  new Intl.DateTimeFormat('en-GB', { timeZone: tz, hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }).format(d);

/** Waktu sholat untuk tanggal kalender (year, month 1–12, day) di lokasi dan zona [tz]. */
export function calculatePrayerTimes(
  year: number,
  month: number,
  day: number,
  lat: number,
  lng: number,
  tz: string
): PrayerTimesResult {
  const params = CalculationMethod.Singapore();
  params.madhab = Madhab.Shafi;
  // adhan memakai komponen tanggal lokal dari objek Date; jam 12 menghindari geser hari.
  const t = new PrayerTimes(new Coordinates(lat, lng), new Date(year, month - 1, day, 12), params);
  const imsak = new Date(t.fajr.getTime() - 10 * 60 * 1000);
  return {
    imsak: hhmm(imsak, tz),
    fajr: hhmm(t.fajr, tz),
    sunrise: hhmm(t.sunrise, tz),
    dhuhr: hhmm(t.dhuhr, tz),
    asr: hhmm(t.asr, tz),
    maghrib: hhmm(t.maghrib, tz),
    sunset: hhmm(t.maghrib, tz),
    isha: hhmm(t.isha, tz),
  };
}
