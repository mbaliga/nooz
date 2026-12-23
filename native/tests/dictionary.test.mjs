// The Android app's own expectations (DictionaryFormattingTest.kt), and the store's part.
import assert from 'node:assert/strict';
import test from 'node:test';
import { entriesFrom, parseMeaning, wordAt, wordForms } from '../src/dictionary.mjs';
import { createFetcher } from '../src/fetcher.mjs';
import { createStore } from '../src/store.mjs';
import { qtLikeDb } from './db.mjs';

const risk = '1. Hazard; danger; peril; exposure to loss, injury, or destruction. The imminent and constant risk of assassination, a risk which has shaken very strong nerves. Macaulay. '
  + '2. (Com.) Hazard of loss; liabillity to loss in property. To run a risk, to incur hazard; to encounter danger. Syn. -- Danger; hazard; peril; jeopardy; exposure. See Danger. '
  + '1. To expose to risk, hazard, or peril; to venture; as, to risk goods on board of a ship; to risk one\'s person in battle; to risk one\'s fame by a publication. '
  + '2. To incur the risk or danger of; as, to risk a battle. Syn. -- To hazard; peril; endanger; jeopard.';

test('a meaning in its senses', () => {
  const s = parseMeaning(risk);
  assert.deepEqual(s.map((x) => x.number), [1, 2, 0, 1, 2, 0]);
  assert.deepEqual(s.map((x) => x.synonyms), [false, false, true, false, false, true]);
  assert.deepEqual(s.map((x) => x.group), [false, false, false, true, false, false]);
  assert.ok(s[0].text.startsWith('Hazard; danger') && s[0].text.endsWith('Macaulay.'));
  assert.ok(s[1].text.startsWith('(Com.) Hazard of loss'));
  assert.equal(s[2].text, 'Danger; hazard; peril; jeopardy; exposure. See Danger.');
});

test('one that has no senses, and numbers that are only numbers', () => {
  assert.deepEqual(parseMeaning('A sweet crystalline quaternary ammonium salt.').map((s) => [s.number, s.group, s.synonyms]), [[0, false, false]]);
  assert.equal(parseMeaning('Prices rose 3.5 percent last quarter, economists say.').length, 1);
  assert.equal(parseMeaning('In all 3. bills').length, 1);
  assert.deepEqual(parseMeaning('   '), []);
});

test('the base of an ending, and the word under a finger', () => {
  assert.ok(wordForms('Running').includes('run'));
  assert.ok(wordForms('quibbles').includes('quibble'));
  assert.ok(wordForms('policies').includes('policy'));
  assert.ok(wordForms('harbour’s').includes('harbour'));
  assert.ok(wordForms('harbours').includes('harbor') && wordForms('organised').includes('organize') && wordForms('theatre').includes('theater'));
  const s = 'He said: “quid-pro-quo,” didn’t he?';
  assert.equal(wordAt(s, 12), 'quid-pro-quo');
  assert.equal(wordAt(s, 26), 'didn’t');
  assert.equal(wordAt(s, 21), 'quid-pro-quo', 'just past its end');
  assert.equal(wordAt('a — b', 2), '');
});

test('the file is read in slices, and only when it is one', () => {
  const file = JSON.stringify({ ALPHA: 'one "quoted" \\ thing', beta: 'two', gamma: '' }, null, 2);
  const first = entriesFrom(file, 0, 2);
  assert.deepEqual(first.rows, [['alpha', 'one "quoted" \\ thing'], ['beta', 'two']]);
  assert.deepEqual(entriesFrom(file, first.next, 2), { rows: [['gamma', '']], next: -1 });
  for (const bad of ['', '<html>"a":"b"', '{"a":"b","c":', '{"a":"b"', '{"a":1}', '["a","b"]']) {
    let at = 0;
    let r;
    do { r = entriesFrom(bad, at, 5); at = r && r.next; } while (r && at > 0);
    assert.equal(r, null, bad);
  }
});

const download = (store, reply) => new Promise((r) => {
  const steps = [];
  createFetcher((url, options, done) => done({ url, ...reply }), store, () => 0).dictionary((fn) => setImmediate(fn), (n, of) => steps.push(n / of), (error) => r({ error, steps }));
});

test('downloaded, looked up, replaced and forgotten', async () => {
  const store = createStore(qtLikeDb());
  const many = {};
  for (let i = 0; i < 2500; i++) many['word' + String.fromCharCode(97 + (i % 26)) + i] = 'meaning ' + i;
  many.quibble = '1. A shift. 2. A pun.';
  const { error, steps } = await download(store, { status: 200, body: JSON.stringify(many) });
  assert.equal(error, '');
  assert.equal(steps.length, 2);
  assert.equal(store.wordCount(), 2501);
  assert.equal(store.setting('dictionary', ''), 'websters-1913');
  assert.deepEqual(store.define('Quibbles'), { word: 'quibble', meaning: '1. A shift. 2. A pun.' });
  assert.equal(store.define('zzz'), null);
  assert.equal((await download(store, { status: 0, body: '' })).error, 'net_unreachable');
  assert.equal(store.wordCount(), 2501, 'a download that never came leaves the one there is');
  assert.equal((await download(store, { status: 200, body: '{"a":"b"' })).error, 'dict_unreadable');
  assert.equal(store.setting('dictionary', ''), '');
  assert.equal(store.wordCount(), 0);
});
