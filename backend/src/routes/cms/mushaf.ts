import { Hono } from 'hono';
import { Env } from '../../types/env';
import { apiResponse } from '../../helpers/response';
import { dashboardAdminAuth } from '../../middleware/dashboardAdminAuth';
import { coordinateFromRow, isMushafMode, pagesWithOrigin, validateCoordinate } from '../../helpers/mushaf';

const cmsMushaf = new Hono<{ Bindings: Env }>();
cmsMushaf.use('*', dashboardAdminAuth);

function pageParams(mode: string, rawSequence: string) {
  const sequence = Number(rawSequence);
  return isMushafMode(mode) && Number.isInteger(sequence) && sequence >= 1 && sequence <= 620
    ? { mode, sequence } : null;
}

cmsMushaf.get('/surah', async (c) => {
  const { results } = await c.env.DB.prepare('SELECT id, nama, asma, jumlah_ayat FROM surah ORDER BY id').all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

/** Ringkasan per mode: halaman, ayat draf/terbit, supaya CMS tahu halaman mana yang belum diisi. */
cmsMushaf.get('/:mode/summary', async (c) => {
  const mode = c.req.param('mode');
  if (!isMushafMode(mode)) return apiResponse(c, 400, false, 'Mode mushaf tidak valid');
  const { results } = await c.env.DB.prepare(
    `SELECT page_sequence AS id,
            SUM(status = 'published') AS published, SUM(status = 'draft') AS draft
       FROM mushaf_ayah_coordinates WHERE mode = ? GROUP BY page_sequence`
  ).bind(mode).all();
  return apiResponse(c, 200, true, 'Success', results ?? []);
});

cmsMushaf.get('/:mode/pages', async (c) => {
  const mode = c.req.param('mode');
  if (!isMushafMode(mode)) return apiResponse(c, 400, false, 'Mode mushaf tidak valid');
  const { results } = await c.env.DB.prepare(
    'SELECT sequence AS id, page_number AS hal, surah_name AS surat, image_url AS file FROM mushaf_pages WHERE mode = ? ORDER BY sequence'
  ).bind(mode).all<any>();
  return apiResponse(c, 200, true, 'Success', pagesWithOrigin(new URL(c.req.url).origin, results ?? []));
});

cmsMushaf.get('/:mode/pages/:sequence/ayahs', async (c) => {
  const key = pageParams(c.req.param('mode'), c.req.param('sequence'));
  if (!key) return apiResponse(c, 400, false, 'Halaman tidak valid');
  const { results } = await c.env.DB.prepare(
    'SELECT * FROM mushaf_ayah_coordinates WHERE mode = ? AND page_sequence = ? ORDER BY surah_number, ayah_number, status'
  ).bind(key.mode, key.sequence).all();
  return apiResponse(c, 200, true, 'Success', (results ?? []).map(coordinateFromRow));
});

cmsMushaf.put('/:mode/pages/:sequence/ayahs', async (c) => {
  const key = pageParams(c.req.param('mode'), c.req.param('sequence'));
  if (!key) return apiResponse(c, 400, false, 'Halaman tidak valid');
  let body: unknown;
  try { body = await c.req.json(); } catch { return apiResponse(c, 400, false, 'JSON tidak valid'); }
  if (!validateCoordinate(body)) return apiResponse(c, 400, false, 'Koordinat tidak valid');
  const page = await c.env.DB.prepare(
    'SELECT surah_name FROM mushaf_pages WHERE mode = ? AND sequence = ?'
  ).bind(key.mode, key.sequence).first<{ surah_name: string }>();
  if (!page) return apiResponse(c, 404, false, 'Halaman tidak ditemukan');
  await c.env.DB.prepare(
    `INSERT INTO mushaf_ayah_coordinates
     (mode, page_sequence, surah_number, ayah_number, surah_name, arabic_text,
      bounding_box, marker_box, highlight_boxes, status, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'draft', CURRENT_TIMESTAMP)
     ON CONFLICT(mode, page_sequence, surah_number, ayah_number, status) DO UPDATE SET
       surah_name=excluded.surah_name, arabic_text=excluded.arabic_text,
       bounding_box=excluded.bounding_box, marker_box=excluded.marker_box,
       highlight_boxes=excluded.highlight_boxes, updated_at=CURRENT_TIMESTAMP`
  ).bind(
    key.mode, key.sequence, body.surah, body.ayah, body.surah_name?.trim() || page.surah_name,
    body.text?.trim() || '', JSON.stringify(body.bounding_box), JSON.stringify(body.marker_box),
    JSON.stringify(body.highlight_boxes)
  ).run();
  return apiResponse(c, 200, true, 'Draf koordinat tersimpan');
});

cmsMushaf.post('/:mode/pages/:sequence/ayahs/:surah/:ayah/publish', async (c) => {
  const key = pageParams(c.req.param('mode'), c.req.param('sequence'));
  const surah = Number(c.req.param('surah'));
  const ayah = Number(c.req.param('ayah'));
  if (!key || !Number.isInteger(surah) || surah < 1 || surah > 114 || !Number.isInteger(ayah) || ayah < 1) {
    return apiResponse(c, 400, false, 'Ayat tidak valid');
  }
  const draft = await c.env.DB.prepare(
    `SELECT * FROM mushaf_ayah_coordinates WHERE mode = ? AND page_sequence = ?
     AND surah_number = ? AND ayah_number = ? AND status = 'draft'`
  ).bind(key.mode, key.sequence, surah, ayah).first();
  if (!draft) return apiResponse(c, 404, false, 'Draf tidak ditemukan');
  await c.env.DB.batch([
    c.env.DB.prepare(
      `DELETE FROM mushaf_ayah_coordinates WHERE mode = ? AND page_sequence = ?
       AND surah_number = ? AND ayah_number = ? AND status = 'published'`
    ).bind(key.mode, key.sequence, surah, ayah),
    c.env.DB.prepare(
      `UPDATE mushaf_ayah_coordinates SET status = 'published', updated_at = CURRENT_TIMESTAMP
       WHERE mode = ? AND page_sequence = ? AND surah_number = ? AND ayah_number = ? AND status = 'draft'`
    ).bind(key.mode, key.sequence, surah, ayah),
  ]);
  return apiResponse(c, 200, true, 'Koordinat diterbitkan');
});

cmsMushaf.delete('/:mode/pages/:sequence/ayahs/:surah/:ayah', async (c) => {
  const key = pageParams(c.req.param('mode'), c.req.param('sequence'));
  const surah = Number(c.req.param('surah'));
  const ayah = Number(c.req.param('ayah'));
  const status = c.req.query('status');
  if (!key || !Number.isInteger(surah) || surah < 1 || surah > 114 || !Number.isInteger(ayah) || ayah < 1 ||
      !['draft', 'published'].includes(status ?? '')) {
    return apiResponse(c, 400, false, 'Ayat atau status tidak valid');
  }
  const result = await c.env.DB.prepare(
    `DELETE FROM mushaf_ayah_coordinates WHERE mode = ? AND page_sequence = ?
     AND surah_number = ? AND ayah_number = ? AND status = ?`
  ).bind(key.mode, key.sequence, surah, ayah, status).run();
  if (!result.meta.changes) return apiResponse(c, 404, false, 'Koordinat tidak ditemukan');
  return apiResponse(c, 200, true, 'Koordinat dihapus');
});

export default cmsMushaf;
