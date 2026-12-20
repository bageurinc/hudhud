import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { coordinateFromRow, isMushafMode, pagesWithOrigin } from '../helpers/mushaf';

const mushaf = new Hono<{ Bindings: Env }>();

mushaf.get('/:mode/pages', async (c) => {
  const mode = c.req.param('mode');
  if (!isMushafMode(mode)) return apiResponse(c, 400, false, 'Mode mushaf tidak valid');
  try {
    const { results } = await c.env.DB.prepare(
      'SELECT sequence AS id, page_number AS hal, surah_name AS surat, image_url AS file FROM mushaf_pages WHERE mode = ? ORDER BY sequence ASC'
    ).bind(mode).all<any>();
    c.header('Cache-Control', 'public, max-age=3600');
    return apiResponse(c, 200, true, 'Success', pagesWithOrigin(new URL(c.req.url).origin, results ?? []));
  } catch {
    return apiResponse(c, 503, false, 'Data mushaf belum tersedia');
  }
});

mushaf.get('/:mode/pages/:sequence/ayahs', async (c) => {
  const mode = c.req.param('mode');
  const sequence = Number(c.req.param('sequence'));
  if (!isMushafMode(mode) || !Number.isInteger(sequence) || sequence < 1 || sequence > 620) {
    return apiResponse(c, 400, false, 'Halaman mushaf tidak valid');
  }
  try {
    const { results } = await c.env.DB.prepare(
      `SELECT * FROM mushaf_ayah_coordinates
       WHERE mode = ? AND page_sequence = ? AND status = 'published'
       ORDER BY surah_number, ayah_number`
    ).bind(mode, sequence).all();
    return apiResponse(c, 200, true, 'Success', (results ?? []).map(coordinateFromRow));
  } catch {
    return apiResponse(c, 503, false, 'Koordinat belum tersedia');
  }
});

export default mushaf;
