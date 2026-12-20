import { Hono } from 'hono';
import { Env } from '../types/env';
import { apiResponse } from '../helpers/response';
import { userAuth, UserVars } from '../middleware/userAuth';
import { leagueSummary, displayName, weekOf } from '../helpers/league';

const progress = new Hono<{ Bindings: Env; Variables: UserVars }>();
progress.use('*', userAuth);

const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;
const TAG_RE = /^[a-z0-9_]{1,32}$/;
const MAX_DAYS_IN = 62;
const HISTORY_DAYS = 400;
const MAX_DAY_XP = 2000;

const int = (v: unknown, min: number, max: number) => {
  const n = Math.trunc(Number(v));
  return Number.isFinite(n) ? Math.min(Math.max(n, min), max) : min;
};
const tags = (v: unknown) =>
  Array.isArray(v) ? [...new Set(v.map(String).filter((t) => TAG_RE.test(t)))].slice(0, 20).join(',') : '';
const split = (s: string | null) => (s ? s.split(',').filter(Boolean) : []);

/** Penghitung lencana (mis. khatam, total dzikir): hanya angka bulat >= 0. */
const cleanStats = (v: unknown) => {
  const out: Record<string, number> = {};
  if (v && typeof v === 'object' && !Array.isArray(v)) {
    for (const [k, val] of Object.entries(v as Record<string, unknown>).slice(0, 40)) {
      if (TAG_RE.test(k)) out[k] = int(val, 0, 1e9);
    }
  }
  return out;
};

const parseStats = (s: string | null) => {
  try {
    return cleanStats(JSON.parse(s ?? '{}'));
  } catch {
    return {};
  }
};

const snapshot = async (db: D1Database, userId: number) => {
  const p = await db
    .prepare('SELECT total_xp, streak, streak_day, longest_streak, stats, updated_at FROM user_progress WHERE user_id = ?')
    .bind(userId)
    .first<{ total_xp: number; streak: number; streak_day: string | null; longest_streak: number; stats: string; updated_at: string }>();
  const since = new Date(Date.now() - HISTORY_DAYS * 86400000).toISOString().slice(0, 10);
  const { results } = await db
    .prepare('SELECT day, xp, missions, prayers, acts FROM user_days WHERE user_id = ? AND day >= ? ORDER BY day')
    .bind(userId, since)
    .all<{ day: string; xp: number; missions: string; prayers: string; acts: string }>();
  return {
    total_xp: p?.total_xp ?? 0,
    streak: p?.streak ?? 0,
    streak_day: p?.streak_day ?? null,
    longest_streak: p?.longest_streak ?? 0,
    stats: parseStats(p?.stats ?? null),
    updated_at: p?.updated_at ?? null,
    days: (results ?? []).map((d) => ({
      day: d.day,
      xp: d.xp,
      missions: split(d.missions),
      prayers: split(d.prayers).map(Number).filter((n) => n >= 1 && n <= 5),
      acts: split(d.acts),
    })),
  };
};

// GET /api/v1/progress — progres tersimpan + ringkasan Liga.
progress.get('/', async (c) => {
  try {
    const userId = c.get('userId');
    const data = await snapshot(c.env.DB, userId);
    const league = await leagueSummary(c.env.DB, userId);
    const { standings, ...leagueInfo } = league;
    return apiResponse(c, 200, true, 'Progres', { ...data, league: leagueInfo });
  } catch (e) {
    console.error('progress/get failed', e);
    return apiResponse(c, 500, false, 'Gagal memuat progres', null);
  }
});

// PUT /api/v1/progress — kirim keadaan lokal (XP total, streak, hari-hari yang berubah).
// Body: { total_xp, streak, streak_day, stats: {..}, days: [{ day, xp, missions[], prayers[], acts[] }] }
progress.put('/', async (c) => {
  try {
    const userId = c.get('userId');
    const body = await c.req.json().catch(() => null);
    if (!body || typeof body !== 'object') return apiResponse(c, 422, false, 'Data progres tidak valid', null);

    const db = c.env.DB;
    const totalXp = int(body.total_xp, 0, 1e9);
    const streak = int(body.streak, 0, 100000);
    const streakDay = typeof body.streak_day === 'string' && DAY_RE.test(body.streak_day) ? body.streak_day : null;
    const stats = cleanStats(body.stats);

    const stmts: D1PreparedStatement[] = [
      db
        .prepare(
          `INSERT INTO user_progress (user_id, total_xp, streak, streak_day, longest_streak, stats, updated_at)
           VALUES (?1, ?2, ?3, ?4, ?3, ?5, CURRENT_TIMESTAMP)
           ON CONFLICT(user_id) DO UPDATE SET
             total_xp = excluded.total_xp,
             streak = excluded.streak,
             streak_day = excluded.streak_day,
             longest_streak = MAX(user_progress.longest_streak, excluded.streak),
             stats = excluded.stats,
             updated_at = CURRENT_TIMESTAMP`
        )
        .bind(userId, totalXp, streak, streakDay, JSON.stringify(stats)),
    ];

    const days = Array.isArray(body.days) ? body.days.slice(0, MAX_DAYS_IN) : [];
    for (const d of days) {
      if (!d || typeof d.day !== 'string' || !DAY_RE.test(d.day)) continue;
      const prayers = Array.isArray(d.prayers)
        ? [...new Set(d.prayers.map(Number).filter((n: number) => Number.isInteger(n) && n >= 1 && n <= 5))].join(',')
        : '';
      stmts.push(
        db
          .prepare(
            `INSERT INTO user_days (user_id, day, xp, missions, prayers, acts, updated_at)
             VALUES (?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)
             ON CONFLICT(user_id, day) DO UPDATE SET
               xp = excluded.xp, missions = excluded.missions, prayers = excluded.prayers,
               acts = excluded.acts, updated_at = CURRENT_TIMESTAMP`
          )
          .bind(userId, d.day, int(d.xp, 0, MAX_DAY_XP), tags(d.missions), prayers, tags(d.acts))
      );
    }
    await db.batch(stmts);

    const league = await leagueSummary(db, userId);
    const { standings, ...leagueInfo } = league;
    const p = await db
      .prepare('SELECT longest_streak, updated_at FROM user_progress WHERE user_id = ?')
      .bind(userId)
      .first<{ longest_streak: number; updated_at: string }>();
    return apiResponse(c, 200, true, 'Progres tersimpan', {
      total_xp: totalXp,
      streak,
      streak_day: streakDay,
      longest_streak: p?.longest_streak ?? streak,
      stats,
      updated_at: p?.updated_at ?? null,
      days_saved: stmts.length - 1,
      league: leagueInfo,
    });
  } catch (e) {
    console.error('progress/put failed', e);
    return apiResponse(c, 500, false, 'Gagal menyimpan progres', null);
  }
});

const CHALLENGE_RE = /^[a-z0-9_]{1,28}$/;

// GET /api/v1/progress/challenge/:id — peserta tantangan pekan ini.
// Klien menandai ikut tantangan lewat stats `ch_<id>` = tanggal Senin (yyyymmdd).
progress.get('/challenge/:id', async (c) => {
  try {
    const id = c.req.param('id');
    if (!CHALLENGE_RE.test(id)) return apiResponse(c, 422, false, 'Tantangan tidak valid', null);
    const week = Number(weekOf().week.replace(/-/g, ''));
    const path = `$.ch_${id}`;
    const filter = `FROM user_progress p JOIN users u ON u.id = p.user_id
       WHERE json_extract(p.stats, ?) = ? AND u.email NOT LIKE '%@hudhud.invalid'`;
    const total = await c.env.DB.prepare(`SELECT COUNT(*) AS n ${filter}`)
      .bind(path, week)
      .first<{ n: number }>();
    const { results } = await c.env.DB.prepare(
      `SELECT u.id, u.name ${filter} ORDER BY (u.id = ?) DESC, p.updated_at DESC LIMIT 5`
    )
      .bind(path, week, c.get('userId'))
      .all<{ id: number; name: string }>();
    return apiResponse(c, 200, true, 'Peserta tantangan', {
      id,
      week,
      count: total?.n ?? 0,
      participants: (results ?? []).map((r) => ({
        name: displayName(r.name),
        is_me: r.id === c.get('userId'),
      })),
    });
  } catch (e) {
    console.error('progress/challenge failed', e);
    return apiResponse(c, 500, false, 'Gagal memuat peserta tantangan', null);
  }
});

export default progress;
