import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { userAuth, UserVars } from '../middleware/userAuth';
import { leagueSummary } from '../helpers/league';

const league = new Hono<{ Bindings: Env; Variables: UserVars }>();
league.use('*', userAuth);

// GET /api/v1/league — grup Liga pekan ini untuk pengguna yang login.
league.get('/', async (c) => {
  try {
    return apiResponse(c, 200, true, 'Liga pekan ini', await leagueSummary(c.env.DB, c.get('userId')));
  } catch (e) {
    console.error('league/get failed', e);
    return apiResponse(c, 500, false, 'Gagal memuat Liga', null);
  }
});

export default league;
