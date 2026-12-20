// Liga pekanan Hudhud. Pekan dimulai Senin 00:00 WIB (UTC+7).

export const TIERS = ['Perunggu', 'Perak', 'Emas', 'Safir', 'Berlian'] as const;
export const COHORT_SIZE = 30;
export const PROMOTE_COUNT = 7;
export const DEMOTE_COUNT = 5;
/** Grup di bawah ukuran ini tidak menurunkan siapa pun. */
export const DEMOTE_MIN_SIZE = 10;

const OFFSET_MS = 7 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

const ymd = (d: Date) => d.toISOString().slice(0, 10);

export type WeekInfo = { week: string; from: string; to: string; endsAt: string };

/** Pekan yang memuat [now]: tanggal Senin–Minggu (WIB) dan akhir pekan dalam UTC. */
export const weekOf = (now: Date = new Date()): WeekInfo => {
  const local = new Date(now.getTime() + OFFSET_MS);
  const dow = (local.getUTCDay() + 6) % 7; // Senin = 0
  const monday = new Date(Date.UTC(local.getUTCFullYear(), local.getUTCMonth(), local.getUTCDate()) - dow * DAY_MS);
  const sunday = new Date(monday.getTime() + 6 * DAY_MS);
  const end = new Date(monday.getTime() + 7 * DAY_MS - OFFSET_MS);
  return { week: ymd(monday), from: ymd(monday), to: ymd(sunday), endsAt: end.toISOString() };
};

export const shiftWeek = (week: string, weeks: number) =>
  ymd(new Date(Date.parse(`${week}T00:00:00Z`) + weeks * 7 * DAY_MS));

/** "Aisyah Rahma" -> "Aisyah R."; satu kata tetap. */
export const displayName = (name: string | null | undefined) => {
  const parts = String(name ?? '').trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return 'Pengguna';
  if (parts.length === 1) return parts[0];
  return `${parts[0]} ${parts[parts.length - 1][0].toUpperCase()}.`;
};

/** Akun uji (smoke test) memakai domain @hudhud.invalid dan tidak tampil di papan orang lain. */
export type Standing = { user_id: number; name: string; photo: string; xp: number; rank: number };

export const groupStandings = async (
  db: D1Database,
  week: string,
  tier: number,
  cohort: number,
  viewerId = 0
): Promise<Standing[]> => {
  const to = shiftWeek(week, 1);
  const { results } = await db
    .prepare(
      `SELECT m.user_id, u.name, u.photo,
              COALESCE((SELECT SUM(d.xp) FROM user_days d
                        WHERE d.user_id = m.user_id AND d.day >= ? AND d.day < ?), 0) AS xp
         FROM league_members m JOIN users u ON u.id = m.user_id
        WHERE m.week = ? AND m.tier = ? AND m.cohort = ?
          AND (u.email NOT LIKE '%@hudhud.invalid' OR m.user_id = ?)
        ORDER BY xp DESC, m.joined_at ASC, m.user_id ASC`
    )
    .bind(week, to, week, tier, cohort, viewerId)
    .all<{ user_id: number; name: string; photo: string | null; xp: number }>();
  return (results ?? []).map((r, i) => ({
    user_id: r.user_id,
    name: displayName(r.name),
    photo: r.photo ?? '',
    xp: Number(r.xp) || 0,
    rank: i + 1,
  }));
};

/** Tier pekan berikutnya dari hasil akhir sebuah grup. */
export const nextTier = (tier: number, rank: number, size: number, xp: number) => {
  if (xp > 0 && rank <= PROMOTE_COUNT) return Math.min(tier + 1, TIERS.length - 1);
  if (size >= DEMOTE_MIN_SIZE && rank > size - DEMOTE_COUNT) return Math.max(tier - 1, 0);
  return tier;
};

export type Membership = { week: string; tier: number; cohort: number };

/** Pastikan pengguna punya grup Liga di pekan [week]; tier diturunkan dari pekan terakhirnya. */
export const ensureMembership = async (db: D1Database, userId: number, week: string): Promise<Membership> => {
  const existing = await db
    .prepare('SELECT week, tier, cohort FROM league_members WHERE user_id = ? AND week = ?')
    .bind(userId, week)
    .first<Membership>();
  if (existing) return existing;

  let tier = 0;
  const prev = await db
    .prepare('SELECT week, tier, cohort FROM league_members WHERE user_id = ? AND week < ? ORDER BY week DESC LIMIT 1')
    .bind(userId, week)
    .first<Membership>();
  if (prev) {
    const standings = await groupStandings(db, prev.week, prev.tier, prev.cohort, userId);
    const me = standings.find((s) => s.user_id === userId);
    tier = me ? nextTier(prev.tier, me.rank, standings.length, me.xp) : prev.tier;
  }

  const last = await db
    .prepare(
      'SELECT cohort, COUNT(*) AS n FROM league_members WHERE week = ? AND tier = ? GROUP BY cohort ORDER BY cohort DESC LIMIT 1'
    )
    .bind(week, tier)
    .first<{ cohort: number; n: number }>();
  const cohort = !last ? 0 : last.n < COHORT_SIZE ? last.cohort : last.cohort + 1;

  await db
    .prepare('INSERT OR IGNORE INTO league_members (user_id, week, tier, cohort) VALUES (?, ?, ?, ?)')
    .bind(userId, week, tier, cohort)
    .run();
  return (
    (await db
      .prepare('SELECT week, tier, cohort FROM league_members WHERE user_id = ? AND week = ?')
      .bind(userId, week)
      .first<Membership>()) ?? { week, tier, cohort }
  );
};

/** Ringkasan Liga untuk pengguna: tier, peringkat, dan papan grup. */
export const leagueSummary = async (db: D1Database, userId: number, now: Date = new Date()) => {
  const info = weekOf(now);
  const m = await ensureMembership(db, userId, info.week);
  const standings = await groupStandings(db, info.week, m.tier, m.cohort, userId);
  const me = standings.find((s) => s.user_id === userId);
  return {
    week: info.week,
    ends_at: info.endsAt,
    tier: m.tier,
    tier_name: TIERS[m.tier],
    next_tier_name: m.tier < TIERS.length - 1 ? TIERS[m.tier + 1] : null,
    promote_count: m.tier < TIERS.length - 1 ? PROMOTE_COUNT : 0,
    demote_count: m.tier > 0 && standings.length >= DEMOTE_MIN_SIZE ? DEMOTE_COUNT : 0,
    size: standings.length,
    rank: me?.rank ?? standings.length + 1,
    weekly_xp: me?.xp ?? 0,
    standings: standings.map((s) => ({ ...s, is_me: s.user_id === userId })),
  };
};
