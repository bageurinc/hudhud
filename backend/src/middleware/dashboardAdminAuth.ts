import { Context, Next } from 'hono';
import { Env } from '../types/env';

/** Perbandingan waktu-tetap (hash dulu agar panjang tak bocor). */
async function sameSecret(a: string, b: string): Promise<boolean> {
  const enc = new TextEncoder();
  const [x, y] = await Promise.all([
    crypto.subtle.digest('SHA-256', enc.encode(a)),
    crypto.subtle.digest('SHA-256', enc.encode(b)),
  ]);
  const xa = new Uint8Array(x);
  const ya = new Uint8Array(y);
  let diff = 0;
  for (let i = 0; i < xa.length; i++) diff |= xa[i] ^ ya[i];
  return diff === 0;
}

/**
 * Autentikasi CMS. Dua jalur: (1) secret Worker `CMS_ADMIN_TOKEN` (dipakai app cms/),
 * (2) bearer dashboard-admin yang divalidasi lewat endpoint profilnya.
 */
export async function dashboardAdminAuth(c: Context<{ Bindings: Env }>, next: Next) {
  const authorization = c.req.header('Authorization') ?? '';
  if (!/^Bearer \S+$/.test(authorization)) {
    return c.json({ success: false, message: 'Token admin diperlukan' }, 401);
  }

  const cmsToken = c.env.CMS_ADMIN_TOKEN;
  if (cmsToken && (await sameSecret(authorization.slice(7), cmsToken))) {
    return next();
  }

  const url = c.env.DASHBOARD_ADMIN_PROFILE_URL;
  if (!url) {
    return c.json({ success: false, message: 'Autentikasi CMS belum dikonfigurasi' }, 503);
  }

  try {
    const response = await fetch(url, {
      headers: { Authorization: authorization, Accept: 'application/json' },
      signal: AbortSignal.timeout(5000),
    });
    if (!response.ok) {
      return c.json({ success: false, message: 'Token admin tidak valid' }, 401);
    }
    const body: any = await response.json();
    if (body?.success === false) {
      return c.json({ success: false, message: 'Token admin tidak valid' }, 401);
    }
    await next();
  } catch {
    return c.json({ success: false, message: 'Layanan autentikasi admin tidak tersedia' }, 503);
  }
}
