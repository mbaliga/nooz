// The Android app's own expectations (TodayInHistoryTest.kt), and the asking.
import assert from 'node:assert/strict';
import test from 'node:test';
import { createFetcher } from '../src/fetcher.mjs';
import { cleanEvent, historyColumn, parseHistory } from '../src/history.mjs';
import { createStore } from '../src/store.mjs';
import { qtLikeDb } from './db.mjs';

const event = (year) => ({ year, text: 'Something happened.', url: 'https://en.wikipedia.org/wiki/X' });
const years = (list) => list.map((e) => e.year);

test('an aside about a picture goes, and any other stays', () => {
  assert.equal(cleanEvent('Japan Air Lines Flight 123 (aircraft involved pictured) crashed into Mount Takamagahara in Japan.'), 'Japan Air Lines Flight 123 crashed into Mount Takamagahara in Japan.');
  assert.equal(cleanEvent('The last known quagga (example pictured), a subspecies of the plains zebra, died.'), 'The last known quagga, a subspecies of the plains zebra, died.');
  assert.equal(cleanEvent('The Kursk (an Oscar-class submarine) suffered an explosion.'), 'The Kursk (an Oscar-class submarine) suffered an explosion.');
});

test('oldest first, over the whole span, the same every time', () => {
  assert.deepEqual(years(historyColumn([2021, 1990, 1099].map(event))), [1099, 1990, 2021]);
  const feed = [2020, 2019, 2018, 2017, 2016, 1980, 1900, 1750, 1500, 1099].map(event);
  const picked = years(historyColumn(feed));
  assert.equal(picked.length, 5);
  assert.deepEqual([picked[0], picked[4]], [1099, 2020]);
  assert.ok(picked.some((y) => y > 1099 && y <= 1900));
  assert.deepEqual(years(historyColumn(feed)), picked);
  assert.deepEqual(years(historyColumn([2000, 1900].map(event))), [1900, 2000]);
  assert.deepEqual([historyColumn([]), historyColumn([event(2000)], 0), years(historyColumn([2000, 1900].map(event), 1))], [[], [], [2000]]);
});

const body = JSON.stringify({ selected: [
  { year: 1972, text: 'A thing (pictured) landed .', pages: [{ content_urls: {} }, { content_urls: { desktop: { page: 'https://en.wikipedia.org/wiki/Thing' } } }] },
  { text: 'No year', pages: [] }, { year: 1066, text: 'A battle.', pages: [{ content_urls: { desktop: { page: 'javascript:alert(1)' } } }] }] });

test('what Wikipedia sends is read, and anything else is not', () => {
  assert.deepEqual(parseHistory(body), [{ year: 1972, text: 'A thing landed.', url: 'https://en.wikipedia.org/wiki/Thing' }, { year: 1066, text: 'A battle.', url: '' }]);
  assert.equal(parseHistory('<html>'), null);
  assert.equal(parseHistory('{}'), null);
});

test('it is asked for once a day, by the day it is here', async () => {
  let now = new Date(2026, 11, 23, 9).getTime();
  const asked = [];
  let answer = { status: 0, body: '' };
  const fetcher = createFetcher((url, options, done) => { asked.push([url, options.agent]); done({ ...answer, url }); }, createStore(qtLikeDb()), () => now);
  const ask = () => new Promise((r) => { fetcher.history(r); });
  assert.deepEqual(await ask(), { error: 'net_unreachable' });
  answer = { status: 200, body };
  assert.deepEqual(years((await ask()).events), [1066, 1972]);
  assert.deepEqual(years((await ask()).events), [1066, 1972]);
  assert.equal(asked.length, 2);
  assert.equal(asked[0][0], 'https://api.wikimedia.org/feed/v1/wikipedia/en/onthisday/selected/12/23');
  assert.match(asked[0][1], /^Nooz /);
  now = new Date(2026, 11, 24, 9).getTime();
  await ask();
  assert.match(asked[2][0], /12\/24$/);
});
