import { DatabaseSync } from 'node:sqlite';

/** node:sqlite in the shape of Qt's LocalStorage. */
export function qtLikeDb() {
  const db = new DatabaseSync(':memory:');
  return {
    transaction(fn) {
      db.exec('BEGIN');
      try {
        fn({
          executeSql(sql, given = []) {
            // As Qt does it: this is what a source with no region ran into.
            const args = given.map((a) => (a === '' ? null : a));
            const st = db.prepare(sql);
            if (/^\s*SELECT/i.test(sql)) { const rows = st.all(...args); return { rows: { length: rows.length, item: (i) => rows[i] }, rowsAffected: 0 }; }
            return { rows: { length: 0, item: () => undefined }, rowsAffected: Number(st.run(...args).changes) };
          },
        });
        db.exec('COMMIT');
      } catch (e) { db.exec('ROLLBACK'); throw e; }
    },
  };
}
