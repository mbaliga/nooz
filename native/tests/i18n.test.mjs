import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { starters, strings } from '../scripts/data.mjs';
import { createI18n } from '../src/i18n.mjs';
import { checkTarget } from '../src/net.mjs';
import { ago, dayLabel } from '../src/when.mjs';

const s = strings();
const i18n = createI18n(s.out, s.locales);

test('every key the screens ask for exists in English, and every native-only one is used', () => {
  assert.deepEqual(s.missing, []);
  assert.deepEqual(s.unused, []);
  assert.ok(Object.keys(s.out.en).length > 40);
});

test('a language that has no translation yet shows English, never a key', () => {
  assert.equal(i18n.text('hi', 'net_unreachable'), s.out.en.net_unreachable);
  assert.notEqual(i18n.text('hi', 'onboarding_done'), s.out.en.onboarding_done);
  assert.equal(i18n.text('en', 'reader_minutes_short', [12]), '12 min');
});

test('the device’s language is found', () => {
  for (const [from, to] of [['hi_IN', 'hi'], ['en_GB', 'en'], ['zh_CN', 'zh-Hans'], ['zh_TW', 'en'], ['pt_BR', 'pt'], ['', 'en'], ['C', 'en'], ['xx', 'en'], ['ar', 'ar']]) assert.equal(i18n.match(from), to, from);
  assert.equal(i18n.rtl('ur'), true);
  assert.equal(i18n.rtl('ta'), false);
});

test('the source catalogue is the Android app’s, whole', () => {
  const kt = readFileSync(new URL('../../core/model/src/main/kotlin/xyz/mdhv/riverwip/model/Starters.kt', import.meta.url), 'utf8');
  const list = starters();
  assert.equal(list.length, (kt.match(/^\s*rss\w*\("/gm) || []).length);
  for (const f of list) assert.ok(checkTarget(f.url).ok, f.url);
});

test('ages and days', () => {
  const now = new Date(2026, 11, 22, 9, 0).getTime();
  assert.deepEqual([1e4, 5 * 6e4, 3 * 36e5, 50 * 36e5, 9 * 864e5].map((d) => ago(now - d, now)), ['1m', '5m', '3h', '2d', '']);
  assert.equal(dayLabel(new Date(2026, 11, 21, 23, 59).getTime(), now), 1);
  assert.equal(dayLabel(now - 1000, now), 0);
});
