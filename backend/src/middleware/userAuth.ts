import { Context, Next } from 'hono';
import { verify } from 'hono/jwt';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';

export type UserVars = { userId: number };

/** Wajib login: Bearer JWT dari /auth/login atau /auth/register. */
export const userAuth = async (c: Context<{ Bindings: Env; Variables: UserVars }>, next: Next) => {
  const header = c.req.header('Authorization') ?? '';
  const token = header.startsWith('Bearer ') ? header.slice(7).trim() : '';
  if (!token) return apiResponse(c, 401, false, 'Silakan masuk terlebih dahulu', null);
  try {
    const payload = await verify(token, c.env.JWT_SECRET, 'HS256');
    const id = Number(payload.sub);
    if (!Number.isInteger(id) || id <= 0) throw new Error('sub tidak valid');
    c.set('userId', id);
  } catch {
    return apiResponse(c, 401, false, 'Sesi berakhir. Silakan masuk lagi.', null);
  }
  await next();
};
