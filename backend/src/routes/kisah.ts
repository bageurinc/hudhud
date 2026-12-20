import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';

const kisah = new Hono<{ Bindings: Env }>();

kisah.get('/kategori', async (c) => {
  const { results } = await c.env.DB.prepare(
    'SELECT id, slug, nama FROM kisah_kategori ORDER BY urutan, id'
  ).all();
  return apiResponse(c, 200, true, 'Success', results || []);
});

kisah.get('/', async (c) => {
  const page = Math.max(1, Number.parseInt(c.req.query('page') || '1', 10) || 1);
  const limit = Math.min(50, Math.max(1, Number.parseInt(c.req.query('limit') || '10', 10) || 10));
  const kategori = c.req.query('kategori');
  const params: unknown[] = [];
  const filter = kategori ? ' AND k.slug = ?' : '';
  if (kategori) params.push(kategori);
  const base = `FROM kisah s JOIN kisah_kategori k ON k.id = s.kategori_id
    JOIN kisah_terjemahan t ON t.kisah_id = s.id AND t.locale = 'id'
    WHERE s.status = 'published'${filter}`;
  const totalRow = await c.env.DB.prepare(`SELECT COUNT(*) AS total ${base}`).bind(...params).first<{ total: number }>();
  const { results } = await c.env.DB.prepare(
    `SELECT s.id, s.slug, s.published_at, k.slug AS kategori_slug,
      k.nama AS kategori_nama, t.judul, t.ringkasan ${base}
      ORDER BY s.published_at DESC, s.id DESC LIMIT ? OFFSET ?`
  ).bind(...params, limit, (page - 1) * limit).all();
  const total = totalRow?.total || 0;
  return apiResponse(c, 200, true, 'Success', results || [], {
    page, limit, total, totalPages: Math.ceil(total / limit),
  });
});

kisah.get('/:id', async (c) => {
  const id = Number(c.req.param('id'));
  if (!Number.isInteger(id) || id < 1) return apiResponse(c, 404, false, 'Kisah tidak ditemukan', null);
  const row = await c.env.DB.prepare(`
    SELECT s.id, s.slug, s.published_at, k.slug AS kategori_slug,
      k.nama AS kategori_nama, t.judul, t.ringkasan, t.isi, t.rujukan
    FROM kisah s JOIN kisah_kategori k ON k.id = s.kategori_id
    JOIN kisah_terjemahan t ON t.kisah_id = s.id AND t.locale = 'id'
    WHERE s.id = ? AND s.status = 'published'
  `).bind(id).first();
  if (!row) return apiResponse(c, 404, false, 'Kisah tidak ditemukan', null);
  return apiResponse(c, 200, true, 'Success', row);
});

export default kisah;
