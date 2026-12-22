// D1 tiruan di atas node:sqlite untuk tes (cukup untuk prepare/bind/first/all/run/batch).
import { DatabaseSync } from 'node:sqlite';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

class Stmt {
  constructor(private db: DatabaseSync, private sql: string, private params: unknown[] = []) {}
  bind(...params: unknown[]) {
    return new Stmt(this.db, this.sql, params);
  }
  private args() {
    return this.params.map((p) => (typeof p === 'boolean' ? Number(p) : p ?? null)) as any[];
  }
  async first<T = any>(col?: string): Promise<T | null> {
    const row = this.db.prepare(this.sql).get(...this.args()) as any;
    if (!row) return null;
    return (col ? row[col] : { ...row }) as T;
  }
  async all<T = any>() {
    const rows = this.db.prepare(this.sql).all(...this.args()) as any[];
    return { results: rows.map((r) => ({ ...r })) as T[], success: true, meta: {} };
  }
  async run() {
    const r = this.db.prepare(this.sql).run(...this.args());
    return { success: true, results: [], meta: { changes: Number(r.changes), last_row_id: Number(r.lastInsertRowid) } };
  }
}

export function createD1(): D1Database {
  const db = new DatabaseSync(':memory:');
  const root = join(__dirname, '..');
  db.exec(readFileSync(join(root, 'schema.sql'), 'utf8'));
  for (const f of readdirSync(join(root, 'migrations')).sort()) {
    const sql = readFileSync(join(root, 'migrations', f), 'utf8');
    // schema.sql sudah memuat kolom yang ditambah migrasi; ALTER ganda diabaikan.
    for (const part of sql.split(/;\s*$/m)) {
      if (!part.trim()) continue;
      try {
        db.exec(part);
      } catch (e: any) {
        if (!/duplicate column/i.test(String(e?.message))) throw e;
      }
    }
  }
  return {
    prepare: (sql: string) => new Stmt(db, sql),
    batch: async (stmts: Stmt[]) => Promise.all(stmts.map((s) => ((s as any).sql.trim().toUpperCase().startsWith('SELECT') ? s.all() : s.run()))),
    exec: async (sql: string) => (db.exec(sql), { count: 0, duration: 0 }),
  } as unknown as D1Database;
}
