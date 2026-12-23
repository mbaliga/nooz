import assert from 'node:assert/strict';
import test from 'node:test';
import { createFetcher, pool } from '../src/fetcher.mjs';
import { createStore, dayStart, daysOf } from '../src/store.mjs';
import { parseOpml, writeOpml } from '../src/opml.mjs';
import { sourceId } from '../src/feed.mjs';
import { qtLikeDb } from './db.mjs';

const NOW = Date.UTC(2026, 11, 22, 12);
const HOUR = 3600000;
const src = (n) => ({ id: sourceId(`https://s${n}.example/feed`), url: `https://s${n}.example/feed`, title: `Source ${n}`, region: 'global' });
const long = Array.from({ length: 4 }, (_, i) => `<p>Paragraph ${i} about the harbour. ${'More words to fill it out. '.repeat(12)}</p>`).join('');
const feed = (n, stories) => `<rss><channel><title>S${n}</title>${stories.map((s) => `<item><title>${s.title}</title><link>https://s${n}.example/${s.slug}</link><description>${s.summary || ''}</description>
  <content:encoded><![CDATA[${s.html || ''}]]></content:encoded><pubDate>${new Date(s.at ?? NOW - HOUR).toUTCString()}</pubDate></item>`).join('')}</channel></rss>`;
const page = (words) => `<html><body><nav>x</nav><article><h1>T</h1><p>${words} ${'and more of the same sentence for length. '.repeat(3)}</p></article></body></html>`;

function world(pages) {
  const db = qtLikeDb();
  const asked = [];
  let now = NOW;
  const store = createStore(db);
  const get = (url, options, done) => {
    asked.push(url);
    const p = pages[url];
    setImmediate(() => done(typeof p === 'number' ? { status: p, body: '', url } : p === undefined ? { status: 0, body: '', url } : { status: 200, body: p, url }));
  };
  const fetcher = createFetcher(get, store, () => now);
  return { db, store, fetcher, asked, pages, set now(t) { now = t; }, get now() { return now; } };
}
const refresh = (w) => new Promise((r) => { w.fetcher.refresh(() => {}, r); });
const article = (w, i) => new Promise((r) => { w.fetcher.article(i, r); });

test('sources, stories, reading and saving survive the app being closed', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'Harbour reopens', slug: 'a', html: long }, { title: 'Election called', slug: 'b', at: NOW - 2 * HOUR }]) });
  assert.equal(w.store.addSources([src(1), src(1)], NOW), 1);
  assert.deepEqual(await refresh(w), { added: 2, tried: 1, failed: 0 });
  const [a, b] = w.store.stories();
  assert.deepEqual([a.title, b.title, b.topic, a.read, a.sourceTitle], ['Harbour reopens', 'Election called', 'politics', false, 'Source 1']);
  w.store.markRead(a.id, NOW);
  w.store.save(a.id, NOW);
  w.store.set('theme', 'dark');

  const again = createStore(w.db);
  assert.equal(again.sources().length, 1);
  assert.equal(again.story(a.id).read, true);
  assert.equal(again.saved()[0].title, 'Harbour reopens');
  assert.equal(again.setting('theme', 'system'), 'dark');
  assert.equal(again.setting('never-set', 7), 7);
});

test('fetching again adds only what is new and keeps what was read', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'One', slug: 'a' }]) });
  w.store.addSources([src(1)], NOW);
  await refresh(w);
  w.store.markRead(w.store.stories()[0].id, NOW);
  w.pages[src(1).url] = feed(1, [{ title: 'One, corrected', slug: 'a' }, { title: 'Two', slug: 'b' }]);
  assert.equal((await refresh(w)).added, 1);
  const one = w.store.stories().find((s) => s.title === 'One, corrected');
  assert.equal(one.read, true);
  assert.equal(w.store.stories({ unread: true }).length, 1);
});

test('one source failing says so on that source and stops nothing', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'One', slug: 'a' }]), [src(2).url]: 503, [src(4).url]: '<html>login</html>', [src(5).url]: 429 });
  w.store.addSources([1, 2, 3, 4, 5].map(src), NOW);
  assert.deepEqual(await refresh(w), { added: 1, tried: 5, failed: 4 });
  assert.deepEqual(w.store.sources().map((s) => s.lastError), ['', 'net_refused', 'net_unreachable', 'net_not_a_feed', 'net_slow_down']);
  w.pages[src(2).url] = feed(2, []);
  await refresh(w);
  assert.equal(w.store.sources()[1].lastError, '');
});

test('an article is fetched once and then read with no network at all', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'Short in feed', slug: 'a', summary: 'Dek.' }, { title: 'Whole in feed', slug: 'b', html: long }]), 'https://s1.example/a': page('The council met on Monday') });
  w.store.addSources([src(1)], NOW);
  await refresh(w);
  const short = w.store.stories().find((s) => s.title === 'Short in feed');
  const whole = w.store.stories().find((s) => s.title === 'Whole in feed');
  assert.match((await article(w, short))[0], /council met/);
  const before = w.asked.length;
  w.pages['https://s1.example/a'] = undefined;
  assert.match((await article(w, short))[0], /council met/);
  assert.equal((await article(w, whole)).length, 4);
  assert.equal(w.asked.length, before, 'nothing was asked for');
});

test('a page that cannot be had leaves the summary, and is tried again next time', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'A', slug: 'a' }]) });
  w.store.addSources([src(1)], NOW);
  await refresh(w);
  const [a] = w.store.stories();
  assert.deepEqual(await article(w, a), []);
  w.pages['https://s1.example/a'] = page('Back online');
  assert.match((await article(w, a))[0], /Back online/);
});

test('keeping the newest for offline brings their text in', async () => {
  const w = world({ [src(1).url]: feed(1, [1, 2, 3].map((n) => ({ title: `Story ${n}`, slug: `p${n}`, at: NOW - n * HOUR }))), 'https://s1.example/p1': page('One'), 'https://s1.example/p2': page('Two') });
  w.store.addSources([src(1)], NOW);
  await refresh(w);
  await new Promise((r) => { w.fetcher.keepForOffline(2, () => {}, r); });
  assert.deepEqual(w.store.stories().map((s) => !!w.store.article(s.id)), [true, true, false]);
});

test('search reads headlines, summaries and the text itself, all words needed', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'Harbour reopens', slug: 'a', html: long }, { title: '100% turnout in Élysée vote', slug: 'b', summary: 'The mayor spoke' }]) });
  w.store.addSources([src(1)], NOW);
  await refresh(w);
  const find = (query) => w.store.stories({ query }).map((s) => s.title);
  assert.deepEqual(find('HARB'), ['Harbour reopens']);
  assert.deepEqual(find('fill paragraph'), ['Harbour reopens']);
  assert.deepEqual(find('mayor vote'), ['100% turnout in Élysée vote']);
  assert.deepEqual(find('élysée'), ['100% turnout in Élysée vote']);
  assert.deepEqual(find('mayor harbour'), []);
  assert.deepEqual(find('100%'), ['100% turnout in Élysée vote']);
  assert.deepEqual(find('_'), []);
  assert.equal(find('').length, 2);
});

test('a saved story outlives its source and the sixty days, text included', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'Keep me', slug: 'a', html: long }, { title: 'Let me go', slug: 'b' }]) });
  w.store.addSources([src(1)], NOW);
  await refresh(w);
  const keep = w.store.stories().find((s) => s.title === 'Keep me');
  w.store.save(keep.id, NOW);
  w.store.removeSource(src(1).id);
  assert.equal(w.store.count(), 0);
  assert.equal(w.store.story(keep.id).title, 'Keep me');
  assert.equal(w.store.article(keep.id).paragraphs.length, 4);
  w.store.unsave(keep.id);
  assert.equal(w.store.story(keep.id), null);
  assert.equal(w.store.article(keep.id), null, 'its text goes with it');
});

test('a story saved before its page loaded gets the text when it comes', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'A', slug: 'a' }]), 'https://s1.example/a': page('Late text') });
  w.store.addSources([src(1)], NOW);
  await refresh(w);
  const [a] = w.store.stories();
  w.store.save(a.id, NOW);
  await article(w, a);
  w.store.removeSource(src(1).id);
  assert.match(w.store.article(a.id).paragraphs[0], /Late text/);
});

test('stories older than sixty days are forgotten, and never let in', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'New', slug: 'a' }, { title: 'Ancient', slug: 'b', at: NOW - 90 * 24 * HOUR }]) });
  w.store.addSources([src(1)], NOW);
  assert.equal((await refresh(w)).added, 1);
  w.store.prune(NOW + 61 * 24 * HOUR);
  assert.equal(w.store.count(), 0);
});

test('stories arriving for a source removed meanwhile are dropped', () => {
  const w = world({});
  assert.equal(w.store.ingest('gone', [{ id: 'x', title: 't', link: '', author: '', publishedAt: NOW, summary: '', image: '', topic: 'general', paragraphs: [] }], NOW), 0);
  assert.equal(w.store.count(), 0);
});

test('what flowed against what was read, by topic', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'Election called', slug: 'a' }, { title: 'Senate vote', slug: 'b' }, { title: 'Cricket final', slug: 'c' }, { title: 'Old election', slug: 'd', at: NOW - 40 * HOUR }]) });
  w.store.addSources([src(1)], NOW);
  await refresh(w);
  w.store.markRead(w.store.stories({ topic: 'sport' })[0].id, NOW);
  assert.deepEqual(w.store.flow(dayStart(NOW), NOW + 1), [{ topic: 'politics', flowed: 2, opened: 0 }, { topic: 'sport', flowed: 1, opened: 1 }]);
});

test('a story read later counts on the day it was read, and never more than flowed', async () => {
  const w = world({ [src(1).url]: feed(1, [{ title: 'Old election', slug: 'a', at: NOW - 40 * HOUR }, { title: 'Senate vote', slug: 'b' }, { title: 'Old cricket', slug: 'c', at: NOW - 40 * HOUR }]) });
  w.store.addSources([{ ...src(1), region: 'india' }, src(2)], NOW);
  await refresh(w);
  w.store.stories().forEach((s) => w.store.markRead(s.id, NOW));
  const today = w.store.loom(NOW, 1, 0);
  assert.deepEqual(today.flow, [{ topic: 'politics', flowed: 1, opened: 1 }], 'cricket did not flow today');
  assert.deepEqual([today.woven.flowed, today.woven.read, today.sources, today.delivered, today.earlier, today.later], [1, 1, 2, 1, true, false]);
  assert.deepEqual(today.regions, [{ region: 'south-asia', read: 3 }]);
  const before = w.store.loom(NOW, 1, 1);
  assert.equal(before.until, today.from);
  assert.deepEqual([before.woven.read, before.later], [0, true]);
  const week = w.store.loom(NOW, 7, 0, 'read');
  assert.deepEqual([week.woven.flowed, week.woven.read, week.earlier, week.contrast.rows[0].topic], [3, 3, false, 'politics']);
});

test('days are the calendar’s', () => {
  const w = daysOf(new Date(2026, 2, 1, 15).getTime(), 7, 0);
  assert.deepEqual([w.from, w.until], [new Date(2026, 1, 23).getTime(), new Date(2026, 2, 2).getTime()]);
  assert.equal(daysOf(new Date(2026, 2, 1, 15).getTime(), 7, 1).until, w.from);
});

test('adding by address: a feed, a site with one feed, a site with several, and neither', async () => {
  const w = world({
    'https://a.example/rss': feed(9, [{ title: 'X', slug: 'x' }]),
    'https://b.example': '<link rel="alternate" type="application/rss+xml" href="https://a.example/rss">',
    'https://c.example': '<link rel="alternate" type="application/rss+xml" title="News" href="/n"><link rel="alternate" type="application/rss+xml" title="Sport" href="/s">',
    'https://d.example': '<p>no feed</p>',
  });
  const add = (u) => new Promise((r) => { w.fetcher.addByUrl(u, r); });
  assert.deepEqual(await add('a.example/rss'), { added: 'S9' });
  assert.equal(w.store.count(), 1);
  assert.deepEqual(await add('b.example'), { added: 'S9' });
  assert.equal(w.store.sources().length, 1, 'the same feed is not added twice');
  assert.deepEqual((await add('c.example')).choices.map((c) => c.title), ['News', 'Sport']);
  assert.deepEqual(await add('d.example'), { error: 'net_no_feed_there' });
  assert.deepEqual(await add('nowhere.example'), { error: 'net_unreachable' });
  assert.deepEqual(await add('not an address'), { error: 'net_not_an_address' });
  assert.deepEqual(await add('192.168.0.1/feed'), { error: 'net_internal' });
});

test('OPML goes out and comes back the same, and a stray file is just empty', () => {
  const list = [{ ...src(1), title: 'Tom & "Jerry" <1>' }, src(2)];
  const back = parseOpml(writeOpml(list));
  assert.deepEqual(back.map((s) => [s.id, s.url, s.title]), list.map((s) => [s.id, s.url, s.title]));
  assert.deepEqual(parseOpml('<opml><body><outline text="Folder"><outline text="A" xmlUrl="http://a.example/f"/><outline text="A again" xmlUrl="https://a.example/f"/></outline></body></opml>').map((s) => s.url), ['https://a.example/f']);
  for (const bad of ['', 'hello', '{"a":1}', '<html></html>']) assert.deepEqual(parseOpml(bad), []);
});

test('the pool never runs more than it was allowed, and finishes once even when every job is instant', () => {
  let open = 0;
  let most = 0;
  let finished = 0;
  const later = [];
  pool([1, 2, 3, 4, 5], 2, (n, next) => { open += 1; most = Math.max(most, open); later.push(() => { open -= 1; next(); next(); }); }, () => { finished += 1; });
  while (later.length) later.shift()();
  pool([1, 2, 3], 2, (n, next) => next(), () => { finished += 1; });
  pool([], 2, () => {}, () => { finished += 1; });
  assert.deepEqual([most, finished], [2, 3]);
});
