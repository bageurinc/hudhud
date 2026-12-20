// Data tetap Al-Qur'an dan pembantu untuk rute /quran.

/** Awal tiap juz (surah, ayat), juz 1..30. */
export const JUZ_STARTS: ReadonlyArray<readonly [number, number]> = [
  [1, 1], [2, 142], [2, 253], [3, 93], [4, 24], [4, 148], [5, 82], [6, 111], [7, 88], [8, 41],
  [9, 93], [11, 6], [12, 53], [15, 1], [17, 1], [18, 75], [21, 1], [23, 1], [25, 21], [27, 56],
  [29, 46], [33, 31], [36, 28], [39, 32], [41, 47], [46, 1], [51, 31], [58, 1], [67, 1], [78, 1],
];

/** Halaman awal tiap juz di mushaf Madinah 604 halaman (nilai lama field `hal`). */
export const JUZ_START_PAGES_MADINAH = [
  1, 22, 42, 62, 82, 102, 121, 142, 162, 182, 201, 222, 242, 262, 282, 302, 322, 342, 362, 382,
  402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
];

export const TOTAL_AYAT = 6236;

/** Nomor juz untuk (surah, ayat). */
export const juzOf = (surah: number, ayah: number) => {
  let juz = 1;
  for (let i = 0; i < JUZ_STARTS.length; i++) {
    const [s, a] = JUZ_STARTS[i];
    if (surah > s || (surah === s && ayah >= a)) juz = i + 1;
    else break;
  }
  return juz;
};

/**
 * Kunci pencarian nama surah: huruf kecil, tanpa diakritik/tanda baca/spasi,
 * huruf ganda dirapatkan. "Al Baqarah", "al-baqarah", "Yaa Siin" -> "albaqarah", "yasin".
 */
export const searchKey = (s: string) =>
  s
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]/g, '')
    .replace(/(.)\1+/g, '$1');

/** Parse bilangan bulat dalam rentang; null bila tidak valid. */
export const intIn = (v: string | undefined, min: number, max: number): number | null => {
  if (v === undefined || !/^\d+$/.test(v)) return null;
  const n = Number(v);
  return n >= min && n <= max ? n : null;
};

/** Escape wildcard LIKE (dipakai dengan ESCAPE '\'). */
export const likePattern = (raw: string) => `%${raw.replace(/[\\%_]/g, (m) => '\\' + m)}%`;

export const ayahAudioUrl = (surah: number, ayah: number) =>
  `https://cdn.equran.id/audio-partial/Misyari-Rasyid-Al-Afasi/${String(surah).padStart(3, '0')}${String(ayah).padStart(3, '0')}.mp3`;
