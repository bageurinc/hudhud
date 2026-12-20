export const MUSHAF_MODES = ['indonesia', 'madinah', 'tajwid'] as const;
export type MushafMode = typeof MUSHAF_MODES[number];

export function isMushafMode(value: string): value is MushafMode {
  return MUSHAF_MODES.includes(value as MushafMode);
}

export type CoordinateInput = {
  surah: number;
  ayah: number;
  surah_name?: string;
  text?: string;
  bounding_box: number[];
  marker_box: number[];
  highlight_boxes: number[][];
};

function validBox(value: unknown): value is number[] {
  return Array.isArray(value) && value.length === 4 &&
    value.every((n) => typeof n === 'number' && Number.isFinite(n) && n >= 0 && n <= 1000) &&
    value[0] < value[2] && value[1] < value[3];
}

export function validateCoordinate(value: any): value is CoordinateInput {
  return value && Number.isInteger(value.surah) && value.surah >= 1 && value.surah <= 114 &&
    Number.isInteger(value.ayah) && value.ayah > 0 &&
    (value.surah_name === undefined || typeof value.surah_name === 'string') &&
    (value.text === undefined || typeof value.text === 'string') &&
    validBox(value.bounding_box) && validBox(value.marker_box) &&
    Array.isArray(value.highlight_boxes) && value.highlight_boxes.length > 0 &&
    value.highlight_boxes.every(validBox);
}

export function coordinateFromRow(row: any) {
  return {
    surah: row.surah_number,
    ayah: row.ayah_number,
    surah_name: row.surah_name,
    text: row.arabic_text,
    bounding_box: JSON.parse(row.bounding_box),
    marker_box: JSON.parse(row.marker_box),
    highlight_boxes: JSON.parse(row.highlight_boxes),
    status: row.status,
    updated_at: row.updated_at,
  };
}

/** URL gambar halaman: path relatif (/media/...) dilengkapi origin Worker yang melayani permintaan. */
export const absoluteImageUrl = (origin: string, url: string) => (url.startsWith('/') ? `${origin}${url}` : url);

type PageRow = { id: number; hal: number; surat: string; file: string };
export const pagesWithOrigin = (origin: string, rows: PageRow[]) =>
  rows.map((r) => ({ ...r, file: absoluteImageUrl(origin, r.file) }));
