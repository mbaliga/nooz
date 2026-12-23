import assert from 'node:assert/strict';
import test from 'node:test';
import { frontPage, inColumns } from '../src/front.mjs';

let clock = 1000;
const s = (id, sourceId, topic, image = '') => ({ id, sourceId, topic, image, publishedAt: clock -= 1 });
const ids = (list) => list.map((x) => x.id).join('');

test('the lead is the newest with a picture among the newest six, else the newest', () => {
  const list = [s('a', '1', 'sport'), s('b', '1', 'tech', 'x'), s('c', '2', 'tech', 'x')];
  assert.equal(frontPage(list).lead.id, 'b');
  assert.equal(frontPage(list, { pictures: false }).lead.id, 'a');
  const late = [1, 2, 3, 4, 5, 6].map((n) => s('n' + n, '1', 'sport')).concat(s('p', '1', 'sport', 'x'));
  assert.equal(frontPage(late).lead.id, 'n1');
  assert.equal(frontPage([]), null);
});

test('the next few come from different sources while there are any', () => {
  const list = [s('a', '1', 'sport'), s('b', '1', 'sport'), s('c', '1', 'tech'), s('d', '2', 'tech'), s('e', '3', 'tech')];
  assert.equal(ids(frontPage(list).seconds), 'bde', 'in order of time, and one from the first source again to fill the place');
});

test('every topic has its place, in the taxonomy’s order, once each, and the page ends', () => {
  const list = Array.from({ length: 30 }, (_, n) => s('i' + n, String(n % 2), n % 3 ? 'sport' : 'politics'));
  const f = frontPage(list, { each: 4 });
  assert.deepEqual(f.sections.map((x) => [x.topic, x.stories.length, x.total]), [['politics', 4, 10], ['sport', 4, 20]]);
  const all = [f.lead, ...f.seconds, ...f.sections.flatMap((x) => x.stories)].map((x) => x.id);
  assert.equal(new Set(all).size, all.length);
  assert.equal(f.shown, all.length);
  assert.equal(f.total, 30);
});

test('columns fill evenly and keep every section', () => {
  const sections = [4, 4, 1, 1, 4].map((n, i) => ({ topic: 't' + i, stories: Array(n).fill(0) }));
  const c = inColumns(sections, 3);
  assert.deepEqual(c.map((x) => x.map((y) => y.topic)), [['t0'], ['t1'], ['t2', 't3', 't4']]);
});
