// Everything the reader has, in one SQLite file on their own device.
//
// `db` is Qt's QtQuick.LocalStorage database, or anything with the same
// transaction(fn) / tx.executeSql(sql, args) shape: the tests use node:sqlite.

import { contrast, sector, weave } from './loom.mjs';
import { wordForms } from './dictionary.mjs';

const DAY = 86400000;
export const KEEP_DAYS = 60;
export const PER_SOURCE = 200;

const SCHEMA = [
  `CREATE TABLE IF NOT EXISTS sources (
     id TEXT PRIMARY KEY, url TEXT NOT NULL, title TEXT NOT NULL, region TEXT NOT NULL DEFAULT '', added_at INTEGER NOT NULL,
     last_ok INTEGER, last_tried INTEGER, last_error TEXT NOT NULL DEFAULT '')`,
  `CREATE TABLE IF NOT EXISTS items (
     id TEXT PRIMARY KEY, source_id TEXT NOT NULL, title TEXT NOT NULL, link TEXT NOT NULL, author TEXT NOT NULL,
     published_at INTEGER NOT NULL, summary TEXT NOT NULL, image TEXT NOT NULL, topic TEXT NOT NULL,
     search TEXT NOT NULL, read_at INTEGER, seen_at INTEGER NOT NULL)`,
  'CREATE INDEX IF NOT EXISTS items_by_time ON items (published_at DESC)',
  'CREATE INDEX IF NOT EXISTS items_by_source ON items (source_id)',
  // The text of an article, from its own feed ("feed") or from its page ("page").
  'CREATE TABLE IF NOT EXISTS articles (item_id TEXT PRIMARY KEY, origin TEXT NOT NULL, body TEXT NOT NULL, search TEXT NOT NULL)',
  // A saved story is a copy, so it outlives its source and the 60 days.
  `CREATE TABLE IF NOT EXISTS saved (
     item_id TEXT PRIMARY KEY, saved_at INTEGER NOT NULL, source_title TEXT NOT NULL, title TEXT NOT NULL, link TEXT NOT NULL,
     author TEXT NOT NULL, published_at INTEGER NOT NULL, summary TEXT NOT NULL, image TEXT NOT NULL, topic TEXT NOT NULL, body TEXT NOT NULL)`,
  'CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  // The dictionary, when the reader has downloaded one.
  'CREATE TABLE IF NOT EXISTS words (word TEXT PRIMARY KEY, meaning TEXT NOT NULL)',
];

const likeTerm = (t) => '%' + t.replace(/[\\%_]/g, (c) => '\\' + c) + '%';
export const searchTerms = (q) => String(q || '').toLowerCase().split(/\s+/).filter((t) => t).slice(0, 8);

/**
 * Qt binds an empty string as NULL. So an empty one is written into the statement
 * instead, where it stays what it is. None of the SQL here has a `?` in quotes.
 */
function bound(tx, sql, args) {
  const kept = [];
  let next = 0;
  const text = sql.replace(/\?/g, () => {
    const value = args[next];
    next += 1;
    if (value === '') return "''";
    kept.push(value);
    return '?';
  });
  return tx.executeSql(text, kept);
}

export function createStore(database) {
  const db = { transaction: (fn) => database.transaction((tx) => fn({ executeSql: (sql, args) => bound(tx, sql, args || []) })) };
  const run = (sql, args) => {
    let out = [];
    db.transaction((tx) => { out = rows(tx.executeSql(sql, args || [])); });
    return out;
  };
  const rows = (rs) => { const out = []; for (let i = 0; i < rs.rows.length; i++) out.push(rs.rows.item(i)); return out; };

  db.transaction((tx) => SCHEMA.forEach((s) => tx.executeSql(s)));

  const ITEM = `SELECT i.id, i.source_id AS sourceId, i.title, i.link, i.author, i.published_at AS publishedAt, i.summary, i.image, i.topic,
      i.read_at AS readAt, s.title AS sourceTitle, (SELECT 1 FROM saved v WHERE v.item_id = i.id) AS isSaved
    FROM items i JOIN sources s ON s.id = i.source_id`;
  const item = (r) => ({
    id: r.id, sourceId: r.sourceId, title: r.title, link: r.link, author: r.author, publishedAt: r.publishedAt, summary: r.summary, image: r.image,
    topic: r.topic, read: r.readAt !== null && r.readAt !== undefined, sourceTitle: r.sourceTitle, saved: !!r.isSaved,
  });

  const store = {
    // ---- sources
    sources: () => run('SELECT id, url, title, region, last_ok AS lastOk, last_tried AS lastTried, last_error AS lastError FROM sources ORDER BY title COLLATE NOCASE'),
    /** Returns how many were new. */
    addSources(list, now) {
      let added = 0;
      db.transaction((tx) => list.forEach((s) => {
        added += tx.executeSql('INSERT OR IGNORE INTO sources (id, url, title, region, added_at) VALUES (?, ?, ?, ?, ?)', [s.id, s.url, s.title || s.url, s.region || '', now]).rowsAffected;
      }));
      return added;
    },
    /** Takes the source and its stories. Saved stories are copies and stay. */
    removeSource(id) {
      db.transaction((tx) => {
        tx.executeSql('DELETE FROM articles WHERE item_id IN (SELECT id FROM items WHERE source_id = ?)', [id]);
        tx.executeSql('DELETE FROM items WHERE source_id = ?', [id]);
        tx.executeSql('DELETE FROM sources WHERE id = ?', [id]);
      });
    },

    // ---- stories
    /** Stores one source's fetched stories and returns how many were new. A story seen before keeps its read mark. */
    ingest(sourceId, items, now) {
      let fresh = 0;
      db.transaction((tx) => {
        // Removed while its feed was on the way: its stories would have no source to belong to.
        if (!tx.executeSql('SELECT 1 FROM sources WHERE id = ?', [sourceId]).rows.length) return;
        tx.executeSql("UPDATE sources SET last_ok = ?, last_tried = ?, last_error = '' WHERE id = ?", [now, now, sourceId]);
        items.slice(0, PER_SOURCE).forEach((i) => {
          if (i.publishedAt < now - KEEP_DAYS * DAY) return;
          const search = (i.title + ' ' + i.summary + ' ' + i.author).toLowerCase();
          const known = tx.executeSql('SELECT 1 FROM items WHERE id = ?', [i.id]).rows.length > 0;
          if (known) {
            tx.executeSql('UPDATE items SET title = ?, summary = ?, image = ?, search = ? WHERE id = ?', [i.title, i.summary, i.image, search, i.id]);
          } else {
            tx.executeSql('INSERT INTO items (id, source_id, title, link, author, published_at, summary, image, topic, search, seen_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
              [i.id, sourceId, i.title, i.link, i.author, i.publishedAt, i.summary, i.image, i.topic, search, now]);
            fresh += 1;
          }
          if (i.paragraphs.length) {
            const body = i.paragraphs;
            tx.executeSql('INSERT OR IGNORE INTO articles (item_id, origin, body, search) VALUES (?, ?, ?, ?)', [i.id, 'feed', JSON.stringify(body), body.join(' ').toLowerCase()]);
          }
        });
      });
      return fresh;
    },
    sourceFailed(sourceId, error, now) { run('UPDATE sources SET last_tried = ?, last_error = ? WHERE id = ?', [now, error, sourceId]); },

    /** Newest first. options: { topic, unread, query, sourceId, limit }. */
    stories(options) {
      const o = options || {};
      const where = [];
      const args = [];
      if (o.topic) { where.push('i.topic = ?'); args.push(o.topic); }
      if (o.sourceId) { where.push('i.source_id = ?'); args.push(o.sourceId); }
      if (o.unread) where.push('i.read_at IS NULL');
      searchTerms(o.query).forEach((t) => {
        where.push("(i.search LIKE ? ESCAPE '\\' OR i.id IN (SELECT item_id FROM articles WHERE search LIKE ? ESCAPE '\\'))");
        args.push(likeTerm(t), likeTerm(t));
      });
      return run(ITEM + (where.length ? ' WHERE ' + where.join(' AND ') : '') + ' ORDER BY i.published_at DESC, i.id LIMIT ?', args.concat([o.limit || 500])).map(item);
    },
    story(id) {
      const found = run(ITEM + ' WHERE i.id = ?', [id])[0];
      if (found) return item(found);
      return store.saved().filter((s) => s.id === id)[0] || null;
    },
    count: () => run('SELECT COUNT(*) AS n FROM items')[0].n,
    markRead(id, now) { run('UPDATE items SET read_at = COALESCE(read_at, ?) WHERE id = ?', [now, id]); },

    // ---- article text
    article(id) {
      const a = run('SELECT origin, body FROM articles WHERE item_id = ?', [id])[0];
      if (a) return { origin: a.origin, paragraphs: JSON.parse(a.body) };
      const s = run('SELECT body FROM saved WHERE item_id = ?', [id])[0];
      const body = s ? JSON.parse(s.body) : [];
      return body.length ? { origin: 'page', paragraphs: body } : null;
    },
    keepArticle(id, paragraphs) {
      db.transaction((tx) => {
        const body = JSON.stringify(paragraphs);
        if (tx.executeSql('SELECT 1 FROM items WHERE id = ?', [id]).rows.length) {
          tx.executeSql('INSERT OR REPLACE INTO articles (item_id, origin, body, search) VALUES (?, ?, ?, ?)', [id, 'page', body, paragraphs.join(' ').toLowerCase()]);
        }
        tx.executeSql('UPDATE saved SET body = ? WHERE item_id = ?', [body, id]);
      });
    },
    /** The newest unread stories with no text on the device yet: what "keep for offline" fetches. */
    withoutText: (limit) => run(ITEM + " WHERE i.read_at IS NULL AND i.link <> '' AND NOT EXISTS (SELECT 1 FROM articles a WHERE a.item_id = i.id) ORDER BY i.published_at DESC LIMIT ?", [limit]).map(item),

    // ---- saved
    save(id, now) {
      const s = store.story(id);
      if (!s) return;
      const text = store.article(id);
      run('INSERT OR IGNORE INTO saved (item_id, saved_at, source_title, title, link, author, published_at, summary, image, topic, body) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [id, now, s.sourceTitle, s.title, s.link, s.author, s.publishedAt, s.summary, s.image, s.topic, JSON.stringify(text ? text.paragraphs : [])]);
    },
    unsave(id) { run('DELETE FROM saved WHERE item_id = ?', [id]); },
    isSaved: (id) => run('SELECT 1 FROM saved WHERE item_id = ?', [id]).length > 0,
    saved: () => run('SELECT item_id AS id, saved_at AS savedAt, source_title AS sourceTitle, title, link, author, published_at AS publishedAt, summary, image, topic FROM saved ORDER BY saved_at DESC')
      .map((s) => ({ id: s.id, sourceId: '', title: s.title, link: s.link, author: s.author, publishedAt: s.publishedAt, summary: s.summary, image: s.image, topic: s.topic, read: false, sourceTitle: s.sourceTitle, saved: true, savedAt: s.savedAt })),

    // ---- what flowed, and what was read
    /**
     * Per topic, how many stories were published in these days and how many were read in them, largest first.
     * As on Android: a story counts as read on the day it was opened, and never more are read than flowed.
     */
    flow: (from, until) => run(`SELECT topic, SUM(CASE WHEN published_at >= ? AND published_at < ? THEN 1 ELSE 0 END) AS flowed,
        SUM(CASE WHEN read_at >= ? AND read_at < ? THEN 1 ELSE 0 END) AS opened FROM items GROUP BY topic ORDER BY flowed DESC, topic`, [from, until, from, until])
      .filter((r) => r.flowed > 0).map((r) => ({ topic: r.topic, flowed: r.flowed, opened: Math.min(r.flowed, r.opened) })),
    /**
     * Everything the Loom shows of `span` days, `back` spans before the ones that end today.
     * order: how the Contrast rows are sorted (flowed, read, gap).
     */
    loom(now, span, back, order) {
      const w = daysOf(now, span, back);
      const flow = store.flow(w.from, w.until);
      const regions = {};
      run('SELECT s.region, COUNT(*) AS n FROM items i JOIN sources s ON s.id = i.source_id WHERE i.read_at >= ? AND i.read_at < ? GROUP BY s.region', [w.from, w.until])
        .forEach((r) => { const k = sector(r.region); regions[k] = (regions[k] || 0) + r.n; });
      return {
        from: w.from, until: w.until, flow, woven: weave(flow), contrast: contrast(flow, order),
        regions: Object.keys(regions).map((region) => ({ region, read: regions[region] })).sort((a, b) => b.read - a.read || (a.region < b.region ? -1 : 1)),
        sources: run('SELECT COUNT(*) AS n FROM sources')[0].n,
        delivered: run('SELECT COUNT(DISTINCT source_id) AS n FROM items WHERE published_at >= ? AND published_at < ?', [w.from, w.until])[0].n,
        earlier: run('SELECT 1 FROM items WHERE published_at < ? LIMIT 1', [w.from]).length > 0,
        later: back > 0,
      };
    },

    // ---- the dictionary
    addWords(rows) {
      db.transaction((tx) => {
        for (let i = 0; i < rows.length; i += 200) {
          const some = rows.slice(i, i + 200);
          tx.executeSql('INSERT OR REPLACE INTO words (word, meaning) VALUES ' + some.map(() => '(?, ?)').join(', '), some.reduce((all, r) => all.concat(r), []));
        }
      });
    },
    forgetWords() { run('DELETE FROM words'); },
    wordCount: () => run('SELECT COUNT(*) AS n FROM words')[0].n,
    /** -> { word: as the dictionary has it, meaning }, or null. */
    define(word) {
      const forms = wordForms(word);
      for (let i = 0; i < forms.length; i++) {
        const r = run('SELECT word, meaning FROM words WHERE word = ?', [forms[i]])[0];
        if (r && r.meaning) return { word: r.word, meaning: r.meaning };
      }
      return null;
    },

    // ---- settings
    setting(key, fallback) {
      const r = run('SELECT value FROM settings WHERE key = ?', [key])[0];
      if (!r) return fallback;
      try { return JSON.parse(r.value); } catch (e) { return fallback; }
    },
    set(key, value) { run('INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)', [key, JSON.stringify(value)]); },

    /** Forgets stories older than 60 days, and any text whose story is gone. */
    prune(now) {
      db.transaction((tx) => {
        tx.executeSql('DELETE FROM items WHERE published_at < ?', [now - KEEP_DAYS * DAY]);
        tx.executeSql('DELETE FROM articles WHERE item_id NOT IN (SELECT id FROM items)');
      });
    },
  };
  return store;
}

/** Midnight at the start of the day [now] falls in, on this device's clock. */
export function dayStart(now) {
  const d = new Date(now);
  d.setHours(0, 0, 0, 0);
  return d.getTime();
}

/** Midnight to midnight around `span` whole days, by the calendar rather than by 24 hours, since some days are 23 or 25. */
export function daysOf(now, span, back) {
  const d = new Date(now);
  const at = (days) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + days).getTime();
  return { from: at(1 - span * (back + 1)), until: at(1 - span * back) };
}
