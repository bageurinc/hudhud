import { Context, Next } from 'hono';
import { Env } from '../types/env';

/** Validate the dashboard-admin bearer with its existing authenticated profile endpoint. */
export async function dashboardAdminAuth(c: Context<{ Bindings: Env }>, next: Next) {
  const authorization = c.req.header('Authorization') ?? '';
  if (!/^Bearer \S+$/.test(authorization)) {
    return c.json({ success: false, message: 'Token admin diperlukan' }, 401);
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
