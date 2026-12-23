// Fetching, with the network handed in: get(url, { kind, accept, agent, timeoutMs, maxBytes }, done)
// calls done({ status, body, url }) once, with status 0 when nothing came back.
// Callbacks rather than promises, because Qt's engine runs these. Parsing goes
// through offload(job, done), so an app can hand it to another thread.

import { DICTIONARY, entriesFrom } from './dictionary.mjs';
import { hostOf, sourceId } from './feed.mjs';
import { dayKey, historyColumn, historyUrl, parseHistory } from './history.mjs';
import { checkTarget } from './net.mjs';
import { work } from './work.mjs';

const FEED = {
  kind: 'feed', timeoutMs: 20000, maxBytes: 5000000,
  accept: 'application/rss+xml, application/atom+xml, application/feed+json, application/xml;q=0.9, text/html;q=0.8, */*;q=0.5',
};
const PAGE = { kind: 'page', timeoutMs: 15000, maxBytes: 3000000, accept: 'text/html, application/xhtml+xml, */*;q=0.5' };
// Wikimedia asks every program to say who it is and where it can be written to.
const HISTORY = { kind: 'json', timeoutMs: 15000, maxBytes: 3000000, accept: 'application/json', agent: 'Nooz (https://asystemofcells.com/contact)' };
const WORDS = { kind: 'json', timeoutMs: 180000, maxBytes: DICTIONARY.maxBytes, accept: 'application/json, text/plain' };
const AT_ONCE = 6;

/** A key in the string catalogue for what went wrong. */
const reason = (r) => (r.status === 0 ? 'net_unreachable' : r.status === 429 ? 'net_slow_down' : 'net_refused');

/** Runs work(item, next) for every item, a few at a time, then done(). */
export function pool(items, width, work, done) {
  let next = 0;
  let open = 0;
  let finished = false;
  const step = () => {
    while (open < width && next < items.length) {
      open += 1;
      let returned = false;
      const index = next;
      next += 1;
      work(items[index], () => { if (returned) return; returned = true; open -= 1; step(); });
    }
    if (open === 0 && next >= items.length && !finished) { finished = true; done(); }
  };
  step();
}

export function createFetcher(get, store, clock, offload) {
  const parse = offload || ((job, done) => done(work(job)));
  const fetchSource = (source, done) => {
    const target = checkTarget(source.url);
    if (!target.ok) { store.sourceFailed(source.id, target.error, clock()); done(0, target.error); return; }
    get(target.url, FEED, (r) => {
      if (r.status < 200 || r.status > 299) { const e = reason(r); store.sourceFailed(source.id, e, clock()); done(0, e); return; }
      parse({ kind: 'feed', body: r.body, source: { id: source.id, url: source.url }, now: clock() }, (feed) => {
        if (!feed) { store.sourceFailed(source.id, 'net_not_a_feed', clock()); done(0, 'net_not_a_feed'); return; }
        done(store.ingest(source.id, feed.items, clock()), '');
      });
    });
  };

  return {
    /** Fetches every source. progress(doneCount, total) as they land, then done({ added, tried, failed }). */
    refresh(progress, done) {
      const sources = store.sources();
      const result = { added: 0, tried: sources.length, failed: 0 };
      let landed = 0;
      pool(sources, AT_ONCE, (s, next) => fetchSource(s, (added, error) => {
        result.added += added;
        if (error) result.failed += 1;
        landed += 1;
        progress(landed, sources.length);
        next();
      }), () => { store.prune(clock()); done(result); });
    },

    /** The text of one story: what is on the device, else its page. done(paragraphs), empty when only the summary can be had. */
    article(item, done) {
      const kept = store.article(item.id);
      if (kept) { done(kept.paragraphs); return; }
      const target = checkTarget(item.link);
      if (!target.ok) { done([]); return; }
      get(target.url, PAGE, (r) => {
        if (r.status < 200 || r.status > 299) { done([]); return; }
        parse({ kind: 'page', body: r.body }, (paragraphs) => {
          if (paragraphs.length) store.keepArticle(item.id, paragraphs);
          done(paragraphs);
        });
      });
    },

    /** Brings the text of the newest unread stories onto the device, so they can be read with no signal. */
    keepForOffline(limit, progress, done) {
      const items = store.withoutText(limit);
      let landed = 0;
      pool(items, 4, (i, next) => this.article(i, () => { landed += 1; progress(landed, items.length); next(); }), () => done(landed));
    },

    /**
     * Adds what the reader typed: a feed, or a site that declares one.
     * done({ added }) with the source's title, done({ choices }) when a page
     * declares several, or done({ error }).
     */
    addByUrl(input, done) {
      const target = checkTarget(input);
      if (!target.ok) { done({ error: target.error }); return; }
      const add = (url, feed) => {
        const source = { id: sourceId(url), url, title: feed.title || hostOf(url), region: '' };
        store.addSources([source], clock());
        store.ingest(source.id, feed.items, clock());
        done({ added: source.title });
      };
      const tryFeed = (url, whenPage) => get(url, FEED, (r) => {
        if (r.status < 200 || r.status > 299) { done({ error: reason(r) }); return; }
        parse({ kind: 'feed', body: r.body, source: { id: sourceId(url), url }, now: clock() }, (feed) => { if (feed) add(url, feed); else whenPage(r); });
      });
      tryFeed(target.url, (r) => {
        parse({ kind: 'discover', body: r.body, url: r.url || target.url }, (found) => {
          if (!found.length) done({ error: 'net_no_feed_there' });
          else if (found.length === 1) tryFeed(found[0].url, () => done({ error: 'net_no_feed_there' }));
          else done({ choices: found.map((f) => ({ url: f.url, title: f.title || f.url })) });
        });
      });
    },

    /** Today's column, asked for once a day. done({ events }), or done({ error }). */
    history(done) {
      const today = dayKey(clock());
      const kept = store.setting('history', null);
      if (kept && kept.day === today) { done({ events: historyColumn(kept.events) }); return; }
      get(historyUrl(clock()), HISTORY, (r) => {
        const events = r.status >= 200 && r.status < 300 ? parseHistory(r.body) : null;
        if (!events || !events.length) { done({ error: r.status === 0 ? 'net_unreachable' : 'net_refused' }); return; }
        store.set('history', { day: today, events });
        done({ events: historyColumn(events) });
      });
    },

    /**
     * Downloads the dictionary into the store, a slice at a time: later(fn) runs fn soon,
     * after whatever else is waiting. progress(done, total), then done(a key for what went wrong, or '').
     */
    dictionary(later, progress, done) {
      get(DICTIONARY.url, WORDS, (r) => {
        if (r.status < 200 || r.status > 299) { done(reason(r)); return; }
        const body = r.body;
        store.set('dictionary', '');
        store.forgetWords();
        const step = (from) => {
          const some = entriesFrom(body, from, 1000);
          if (!some) { store.forgetWords(); done('dict_unreadable'); return; }
          store.addWords(some.rows);
          if (some.next < 0) { store.set('dictionary', DICTIONARY.id); done(''); return; }
          progress(some.next, body.length);
          later(() => step(some.next));
        };
        step(0);
      });
    },
  };
}
