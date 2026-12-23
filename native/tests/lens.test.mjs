// The Android app's own expectations (LensGuardTest.kt), and what this port adds.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { checkRewrite } from '../src/guard.mjs';
import { LEXICON, detect, marksIn, sentenceAround, tidyTerms } from '../src/lens.mjs';

const kotlin = (p) => readFileSync(new URL(`../../core/model/src/${p}`, import.meta.url), 'utf8');

test('the word lists are the Android app’s, whole', () => {
  const kt = kotlin('main/kotlin/xyz/mdhv/riverwip/model/BiasLexicon.kt').replace(/\/\/.*$/gm, '');
  const quoted = kt.slice(kt.indexOf('val terms'), kt.indexOf('val matchers')).match(/"[^"]+"/g).length;
  assert.deepEqual(LEXICON.map((c) => c.key), ['loaded_verb', 'intensifier', 'emotive_adjective', 'editorializing_hedge']);
  assert.equal(LEXICON.reduce((n, c) => n + c.terms.length, 0), quoted);
  assert.ok(quoted > 150);
});

test('a loaded verb is found, with its evidence and its place', () => {
  const s = 'Modi slammed the opposition in a shocking move.';
  const marks = detect(s);
  assert.deepEqual(marks.map((m) => [m.term, m.category]), [['slammed', 'loaded_verb'], ['shocking', 'emotive_adjective']]);
  assert.equal(s.slice(marks[0].start, marks[0].end), 'slammed');
});

test('marks never overlap, come in order, and a phrase is one of them', () => {
  const marks = detect('So-called experts very clearly got it wrong.');
  for (let i = 1; i < marks.length; i++) assert.ok(marks[i].start >= marks[i - 1].end);
  assert.deepEqual(marks.map((m) => m.text), ['So-called', 'very', 'clearly']);
});

test('plain text has none, and a word inside another word is not one', () => {
  assert.deepEqual(detect('The committee met on Tuesday to review the budget.'), []);
  assert.deepEqual(detect('Everything about Gravesend and the direst. Reclaimed. unvery veryé'), []);
});

test('a silenced word is silent and the others are not', () => {
  const marks = detect('Modi slammed the opposition in a shocking move.', { off: ['slammed'] });
  assert.deepEqual(marks.map((m) => m.term), ['shocking']);
});

test('a reader’s own word is found and says that it is theirs', () => {
  assert.deepEqual(detect('The committee met to review the budget.', { own: ['committee'] }).map((m) => [m.text, m.category]), [['committee', 'custom']]);
  assert.deepEqual(detect('Plain text.', { own: ['', '   '] }), []);
  assert.deepEqual(detect('An #ad, and C++ too.', { own: ['#ad', 'c++'] }).map((m) => m.text), ['#ad', 'C++']);
  // Silencing the shipped word does not silence the reader's.
  assert.deepEqual(detect('very', { off: ['very'], own: ['very'] }).map((m) => m.category), ['custom']);
  assert.deepEqual(tidyTerms(['  so  far ', 'So far', '']), ['so far']);
});

test('the same marks as one regular expression for each word, the way Android finds them', () => {
  const words = LEXICON.flatMap((c) => c.terms).concat(['the', 'minister', 'said', 'out', 'say', 'hit', 'walked', 'it', 'is', 'of', 'course', 'a', '.', ',', ';', '—']);
  let seed = 7;
  const next = (n) => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n; };
  const byLength = LEXICON.flatMap((c) => c.terms.map((term) => ({ term, category: c.key }))).sort((a, b) => b.term.length - a.term.length);
  for (let round = 0; round < 60; round++) {
    const text = Array.from({ length: 80 }, () => { const w = words[next(words.length)]; return next(4) ? w : w[0].toUpperCase() + w.slice(1); }).join(next(5) ? ' ' : '-');
    const all = byLength.flatMap((t) => [...text.matchAll(new RegExp('\\b' + t.term.replace(/[-]/g, '\\-') + '\\b', 'gi'))].map((m) => ({ start: m.index, end: m.index + m[0].length, term: t.term })));
    all.sort((a, b) => a.start - b.start || b.end - a.end);
    const kept = [];
    for (const m of all) if (!kept.length || m.start >= kept[kept.length - 1].end) kept.push(m);
    assert.deepEqual(detect(text).map((m) => [m.start, m.end, m.term]), kept.map((m) => [m.start, m.end, m.term]), text);
  }
});

test('places hold in text whose lower case is longer', () => {
  const s = 'İstanbul’s mayor slammed it';
  const [m] = detect(s);
  assert.equal(s.slice(m.start, m.end), 'slammed');
});

test('an article’s marks say which paragraph, and the sentence around one is its own', () => {
  const p = ['One.', 'He met Mr. Shah. “Critics slammed the 3.5% rise.” It ended.'];
  const [m] = marksIn(p);
  assert.equal(m.paragraph, 1);
  assert.equal(sentenceAround(p[1], m.start, m.end).text, '“Critics slammed the 3.5% rise.”');
  assert.equal(sentenceAround('No stop and a very long line', 14, 18).text, 'No stop and a very long line');
});

test('every seeded falsehood in a rewrite is caught', () => {
  const corpus = [
    ['The report says 412 people were affected in the region.', 'The report says 512 people were affected in the region.', 'number_added'],
    ['Officials confirmed 9 arrests overnight.', 'Officials confirmed 9 arrests and 3 injuries overnight.', 'number_added'],
    ['Prices rose 3.5% last quarter.', 'Prices rose last quarter.', 'number_removed'],
    ['Turnout reached 1,200 at the rally.', 'Turnout reached 1,500 at the rally.', 'number_added'],
    ['Modi met Biden in Delhi on Tuesday.', 'Modi met Trump in Delhi on Tuesday.', 'name_added'],
    ['The court ruled against the ministry.', 'The Supreme Court ruled against the ministry.', 'name_added'],
    ['Reuters reported the outage on Friday.', 'It was reported the outage on Friday.', 'name_removed'],
    ['The minister said the deal was not approved.', 'The minister said the deal was approved.', 'negation_changed'],
    ['Investigators found evidence of tampering.', 'Investigators found no evidence of tampering.', 'negation_changed'],
    ["She couldn't confirm the figures.", 'She could confirm the figures.', 'negation_changed'],
    ['She couldn’t confirm the figures.', 'She could confirm the figures.', 'negation_changed'],
    ['The deal was not approved.', 'The deal was rejected.', 'negation_changed'],
  ];
  for (const [from, to, kind] of corpus) {
    const v = checkRewrite(from, to);
    assert.equal(v.accepted, false, to);
    assert.ok(v.problems.some((p) => p.kind === kind), `${kind}: ${JSON.stringify(v.problems)}`);
  }
});

test('a faithful rewrite passes', () => {
  for (const [from, to] of [
    ['Modi slammed the opposition over 3 bills.', 'Modi criticized the opposition over 3 bills.'],
    ['The report was utterly damning for the ministry.', 'The report was damaging for the ministry.'],
    ['Officials reportedly ignored 12 warnings.', 'Officials ignored 12 warnings.'],
    ['The bill was blasted by 4 senators.', 'The bill was opposed by 4 senators.'],
  ]) assert.deepEqual(checkRewrite(from, to), { accepted: true, problems: [] });
});
