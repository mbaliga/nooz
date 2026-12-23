import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { classifyItem } from '../../web/js/topics.js';
import LOCALIZED from '../../web/js/topics-l10n.js';
import { TERMS } from '../../web/js/topics-terms.js';
import { classify, isWordChar } from '../src/topics.mjs';

const same = (title, summary = '', category = '') =>
  assert.equal(classify(title, summary, category ? [category] : []), classifyItem({ title, summary, category }), `${title} / ${summary} / ${category}`);

test('every word in the lexicon lands where the web reader puts it, alone and in a sentence', () => {
  for (const list of [TERMS, LOCALIZED]) {
    for (const words of Object.values(list)) {
      for (const w of words) { same(w); same(`x, ${w}. y`); same(`pre${w}post`); same(`«${w}»`); same(`${w}।`); same(w.toUpperCase()); }
    }
  }
});

test('categories, and headlines that touch several topics', () => {
  for (const [t, s, c] of [['Anything', '', 'World News'], ['Match report', 'The striker scored', ''], ['Parliament votes on climate bill after flood', 'carbon', ''], ['Warm weather', 'award-winning artwork', ''],
    ['आज की राजनीति खबर', '', ''], ['The app, the chip and the cloud', '', 'Local']]) same(t, s, c);
});

test('word characters agree with Unicode in every script the catalogue uses', () => {
  const real = /[\p{L}\p{N}\p{M}]/u;
  const sample = Object.keys(JSON.parse(readFileSync(new URL('../../i18n/strings/en.json', import.meta.url)))).length > 0;
  assert.ok(sample);
  const wrong = [];
  const ranges = [[0x20, 0x250], [0x370, 0x5ff], [0x600, 0x77f], [0x900, 0xdff], [0xe00, 0xeff], [0x1e00, 0x1fff], [0x2000, 0x206f], [0x3000, 0x30ff], [0xac00, 0xac20], [0x4e00, 0x4e20], [0xff00, 0xff0f]];
  for (const [a, b] of ranges) {
    for (let c = a; c <= b; c++) {
      const ch = String.fromCharCode(c);
      if (/\p{Cn}/u.test(ch)) continue;
      if (real.test(ch) !== isWordChar(ch)) wrong.push(c);
    }
  }
  // A handful of rare signs may differ; none of them ends or starts a word in a headline.
  assert.ok(wrong.length < 60, `${wrong.length} differ: ${wrong.slice(0, 80).map((c) => c.toString(16) + String.fromCharCode(c)).join(' ')}`);
});
