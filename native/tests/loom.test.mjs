// The Android app's own expectations (DayLoomLayoutTest.kt), and what this port adds.
import assert from 'node:assert/strict';
import test from 'node:test';
import { H, WAIST, compact, contrast, percent, sector, spoken, topicAt, weave } from '../src/loom.mjs';
import { strings } from '../scripts/data.mjs';
import { createI18n } from '../src/i18n.mjs';

const flow = (...rows) => rows.map(([topic, flowed, opened = 0]) => ({ topic, flowed, opened }));
const band = (loom, topic) => loom.bands.find((b) => b.topic === topic);
const near = (a, b) => assert.ok(Math.abs(a - b) < 1e-6, `${a} is not ${b}`);

test('an empty day is an empty loom', () => assert.deepEqual(weave([]), { bands: [], flowed: 0, read: 0 }));

test('the top is as wide as the supply', () => {
  const l = weave(flow(['politics', 300], ['sport', 100]));
  near(band(l, 'politics').stations[0].w, band(l, 'sport').stations[0].w * 3);
});

test('what was not read pinches out at the waist', () => {
  const [b] = weave(flow(['tech', 100])).bands;
  assert.equal(b.stations.length, 2);
  assert.equal(b.stations[1].y, WAIST);
  assert.ok(b.stations[1].w < 1);
});

test('what was read reaches the foot, as wide as its share', () => {
  const l = weave(flow(['politics', 100, 3], ['climate', 100, 1]));
  assert.equal(band(l, 'politics').stations[2].y, H);
  near(band(l, 'politics').stations[2].w, band(l, 'climate').stations[2].w * 3);
  assert.equal(l.read, 4);
});

test('the unread are drawn first and the most read last', () => {
  const l = weave(flow(['politics', 100, 5], ['climate', 100, 1], ['sport', 100]));
  assert.deepEqual(l.bands.map((b) => b.topic), ['sport', 'climate', 'politics']);
});

test('no more is read than flowed', () => assert.equal(weave(flow(['tech', 2, 99])).read, 2));

test('a finger finds the tube it is on', () => {
  const l = weave(flow(['politics', 100, 5], ['sport', 100]));
  for (const b of l.bands) assert.equal(topicAt(l, b.stations[0].x, 1), b.topic);
  assert.equal(topicAt(l, 210, H - 1), 'politics');
  assert.equal(topicAt(l, 2, 700), '');
});

test('counts are short, and shares never contradict them', () => {
  assert.deepEqual([950, 10000, 12345, 2500000].map(compact), ['950', '10k', '12.3k', '2.5M']);
  assert.deepEqual([percent(199, 200), percent(1, 300), percent(0, 9), percent(9, 9), percent(0, 0)], [99, 1, 0, 100, 0]);
});

test('the contrast: shares, the order asked for, and the widest gap', () => {
  const f = flow(['politics', 60, 1], ['science', 30, 9], ['sport', 10]);
  const c = contrast(f);
  assert.deepEqual(c.rows.map((r) => [r.topic, r.flowedShare, r.readShare]), [['politics', 60, 10], ['science', 30, 90], ['sport', 10, 0]]);
  assert.deepEqual(contrast(f, 'read').rows.map((r) => r.topic), ['science', 'politics', 'sport']);
  assert.deepEqual(contrast(f, 'gap').rows.map((r) => r.topic), ['politics', 'sport', 'science']);
  assert.equal(c.widest.topic, 'politics');
  assert.equal(c.most, 90);
  assert.equal(contrast(flow(['politics', 5])).widest, null, 'nothing read is not a gap in one topic');
});

test('regions fold as on Android', () => assert.deepEqual(['india', 'europe', 'africa', '', 'americas'].map(sector), ['south-asia', 'europe-africa', 'europe-africa', 'global', 'americas']));

test('it says what flowed and was never read, in the reader’s language', () => {
  const s = strings();
  const i18n = createI18n(s.out, s.locales);
  const tr = (tag) => (k, a) => i18n.text(tag, k, a);
  const l = weave(flow(['politics', 40, 2], ['sport', 90]));
  assert.equal(spoken(tr('en'), l, 5), 'Day loom. 130 stories flowed from your 5 sources: Sport 90, Politics 40. You read 2: Politics 2.');
  assert.equal(spoken(tr('en'), weave([]), 1), 'Nothing flowed from your 1 source this day.');
  assert.ok(!/flowed|You read/.test(spoken(tr('hi'), l, 5)));
});
