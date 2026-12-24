import { Hono } from 'hono';
import { cors } from 'hono/cors';
import { Env } from './types/env';

// Import domain route modules
import waktusolatRouter from './routes/waktusolat';
import quranRouter from './routes/quran';
import mushafRouter from './routes/mushaf';
import cmsMushafRouter from './routes/cms/mushaf';
import doaRouter from './routes/doa';
import haditsRouter from './routes/hadits';
import artikelRouter from './routes/artikel';
import profileRouter from './routes/profile';
import authRouter from './routes/auth';
import progressRouter from './routes/progress';
import leagueRouter from './routes/league';
import extraRouter from './routes/extra';
import cmsDoaRouter from './routes/cms/doa';
import cmsArtikelRouter from './routes/cms/artikel';
import masjidRouter from './routes/masjid';
import kisahRouter from './routes/kisah';
import kuisRouter from './routes/kuis';
import cmsKisahRouter from './routes/cms/kisah';
import cmsTerjemahanRouter from './routes/cms/terjemahan';
import cmsDataRouter from './routes/cms/data';
import cmsTajwidRouter from './routes/cms/tajwid';
import { bumpCacheEpoch } from './helpers/cache';

const app = new Hono<{ Bindings: Env }>();

// Enable Global CORS
app.use(
  '/*',
  cors({
    origin: '*',
    allowHeaders: ['Content-Type', 'Authorization'],
    allowMethods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
  })
);

// Root Healthcheck
app.get('/', (c) => {
  return c.json({
    status: 'online',
    service: 'Hudhud Islamic App API',
    engine: 'Cloudflare Workers (Edge Serverless)',
    version: '2.0.0',
    database: 'Cloudflare D1 SQLite',
  });
});

// Create API v1 sub-router
const api = new Hono<{ Bindings: Env }>();

// Mount all modular routes
api.route('/waktusolat', waktusolatRouter);
api.route('/quran', quranRouter);
api.route('/mushaf', mushafRouter);
api.route('/doa', doaRouter);
api.route('/hadits', haditsRouter);
api.route('/artikel', artikelRouter);
api.route('/kisah', kisahRouter);
api.route('/kuis', kuisRouter);
api.route('/masjid', masjidRouter);
api.route('/profile', profileRouter);
api.route('/auth', authRouter);
api.route('/progress', progressRouter);
api.route('/league', leagueRouter);
api.route('/', extraRouter); // /event, /notif, /fcm
// Setiap perubahan lewat CMS yang berhasil menaikkan versi cache edge, supaya hasil edit langsung tampil di app.
api.use('/cms/*', async (c, next) => {
  await next();
  if (c.req.method !== 'GET' && c.res.status < 400 && !c.req.path.endsWith('/row')) await bumpCacheEpoch(c.env.DB);
});
api.route('/cms/doa', cmsDoaRouter);
api.route('/cms/artikel', cmsArtikelRouter);
api.route('/cms/kisah', cmsKisahRouter);
api.route('/cms/mushaf', cmsMushafRouter);
api.route('/cms/terjemahan', cmsTerjemahanRouter);
api.route('/cms/data', cmsDataRouter);
api.route('/cms/tajwid', cmsTajwidRouter);

// CMS (SPA): berkas statis dilayani langsung oleh Workers Static Assets; path lain di bawah /fe/cms jatuh ke index.html.
app.get('/fe/cms/*', async (c) => {
  if (!c.env.ASSETS) return c.json({ code: 404, message: 'CMS belum dibangun' }, 404);
  if (/\.[a-z0-9]+$/i.test(c.req.path)) return c.notFound(); // berkas yang tidak ada: 404, bukan index.html
  return c.env.ASSETS.fetch(new Request(new URL('/fe/cms/', c.req.url).toString(), { headers: c.req.raw.headers }));
});

// Media Streamer (Cloudflare R2 Bucket) — Mendukung path bertingkat seperti /media/files/xxx.png
app.get('/media/*', async (c) => {
  const path = c.req.path.replace(/^\/media\//, '');
  if (!path) return c.json({ code: 400, message: 'Key path media diperlukan' }, 400);

  if (!c.env.MEDIA_BUCKET) {
    return c.json({ code: 404, message: 'Bucket media tidak dikonfigurasi' }, 404);
  }
  try {
    const object = await c.env.MEDIA_BUCKET.get(path);
    if (!object) {
      return c.json({ code: 404, message: 'Media tidak ditemukan' }, 404);
    }
    const headers = new Headers();
    object.writeHttpMetadata(headers);
    headers.set('etag', object.httpEtag);
    headers.set('Cache-Control', 'public, max-age=31536000, immutable');

    // Fallback Content-Type jika belum ada di metadata
    if (!headers.get('content-type')) {
      if (path.endsWith('.png')) headers.set('content-type', 'image/png');
      else if (path.endsWith('.jpg') || path.endsWith('.jpeg')) headers.set('content-type', 'image/jpeg');
      else if (path.endsWith('.webp')) headers.set('content-type', 'image/webp');
      else if (path.endsWith('.svg')) headers.set('content-type', 'image/svg+xml');
    }

    return new Response(object.body, { headers });
  } catch (e) {
    return c.json({ code: 500, message: 'Gagal mengambil media' }, 500);
  }
});

// Galat yang lolos dari rute: JSON 500 yang seragam, detailnya hanya di log.
app.onError((err, c) => {
  console.error('unhandled', c.req.method, c.req.path, err);
  return c.json({ success: false, code: 500, message: 'Terjadi kesalahan pada server', data: {} }, 500);
});
app.notFound((c) => c.json({ success: false, code: 404, message: 'Alamat tidak ditemukan', data: {} }, 404));

// Register API v1 to Main App
app.route('/api/v1', api);

export default app;
