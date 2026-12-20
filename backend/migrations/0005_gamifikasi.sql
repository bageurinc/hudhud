-- Gamifikasi Hudhud: XP, streak, progres harian (misi/sholat/aktivitas),
-- dan keanggotaan Liga pekanan. XP pekanan untuk Liga dihitung dari user_days.

CREATE TABLE IF NOT EXISTS user_progress (
    user_id INTEGER PRIMARY KEY,
    total_xp INTEGER NOT NULL DEFAULT 0,
    streak INTEGER NOT NULL DEFAULT 0,
    streak_day TEXT,
    longest_streak INTEGER NOT NULL DEFAULT 0,
    stats TEXT NOT NULL DEFAULT '{}',
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- Satu baris per pengguna per tanggal lokal (yyyy-mm-dd).
CREATE TABLE IF NOT EXISTS user_days (
    user_id INTEGER NOT NULL,
    day TEXT NOT NULL,
    xp INTEGER NOT NULL DEFAULT 0,
    missions TEXT NOT NULL DEFAULT '',
    prayers TEXT NOT NULL DEFAULT '',
    acts TEXT NOT NULL DEFAULT '',
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, day),
    FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_user_days_day ON user_days(day);

-- Keanggotaan Liga per pekan (week = tanggal Senin, WIB).
-- tier: 0 Perunggu, 1 Perak, 2 Emas, 3 Safir, 4 Berlian. Satu grup (cohort) maks 30 orang.
CREATE TABLE IF NOT EXISTS league_members (
    user_id INTEGER NOT NULL,
    week TEXT NOT NULL,
    tier INTEGER NOT NULL DEFAULT 0,
    cohort INTEGER NOT NULL DEFAULT 0,
    joined_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, week),
    FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_league_group ON league_members(week, tier, cohort);
