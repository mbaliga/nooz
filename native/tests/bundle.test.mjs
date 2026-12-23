// The files Qt loads, rather than the modules they were made from.
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

const read = (p) => readFileSync(new URL(`../${p}`, import.meta.url), 'utf8');

test('the bundle runs with nothing but the language, and offers what the QML calls', () => {
  const code = read('build/nooz.js');
  assert.ok(code.startsWith('.pragma library\n'));
  const context = vm.createContext({});
  vm.runInContext(code.replace('.pragma library', ''), context);
  const qml = read('qml/Session.qml');
  const called = [...new Set([...qml.matchAll(/Core\.Nooz\.(\w+)/g)].map((m) => m[1]))];
  assert.ok(called.length > 8);
  for (const name of called) assert.notEqual(context.Nooz[name], undefined, name);
  assert.equal(context.Nooz.STARTERS.length, 141);
});

test('the parsing thread answers what it is asked, by number', () => {
  const said = [];
  const WorkerScript = { sendMessage: (m) => said.push(m) };
  vm.runInNewContext(read('build/worker.js'), { WorkerScript });
  WorkerScript.onMessage({ id: 7, job: { kind: 'page', body: '<article><p>' + 'A sentence that is long enough to count. '.repeat(4) + '</p></article>' } });
  WorkerScript.onMessage({ id: 8, job: { kind: 'feed', body: 'no', source: { id: 'x', url: 'https://x.example' }, now: 0 } });
  assert.equal(said[0].id, 7);
  assert.equal(said[0].result.length, 1);
  assert.deepEqual([said[1].id, said[1].result], [8, null]);
});

test('nothing Qt 5.12’s engine lacks is used', () => {
  for (const file of ['build/nooz.js', 'build/worker.js']) {
    // The data is words in thirty languages; only the code is looked at.
    const code = read(file).split('\n').filter((l) => !/^\s*(\/\/|var DEFAULT = )/.test(l) && l.length < 1000).join('\n');
    for (const [what, pattern] of [
      ['optional chaining', /\?\.[A-Za-z_([]/], ['??', /\?\?/], ['object spread', /\{\s*\.\.\./], ['catch with no name', /catch\s*\{/],
      ['a Unicode or sticky expression', /\/[gim]*[uys][gimuys]*[\s.;,)]/], ['lookbehind', /\(\?<[=!]/], ['a named group', /\(\?<[A-Za-z]/], ['async', /\basync\b|\bawait\b/],
      ['a newer method', /\.(flat|flatMap|padStart|padEnd|trimStart|trimEnd|matchAll|replaceAll|at|fromEntries|finally)\(/], ['Object.entries or values', /Object\.(entries|values|fromEntries)\(/],
      ['a browser', /\b(document|window|fetch|localStorage|DOMParser|URL)\b\s*[.(]/],
    ]) {
      const hit = pattern.exec(code);
      assert.equal(hit, null, `${file}: ${what}: ${hit && code.slice(Math.max(0, hit.index - 60), hit.index + 60)}`);
    }
  }
});

test('every page and part the QML names is there, and staged beside its fonts', () => {
  for (const to of ['click', 'linux']) {
    for (const f of ['Main.qml', 'qml/App.qml', 'qml/pages/StandPage.qml', 'build/nooz.js', 'build/worker.js', 'fonts/pt_serif_regular.ttf']) assert.ok(existsSync(new URL(`../build/${to}/${f}`, import.meta.url)), `${to}/${f}`);
  }
  const theme = read('qml/Theme.qml');
  for (const m of theme.matchAll(/"\.\.\/(fonts\/[^"]+)"/g)) assert.ok(existsSync(new URL(`../build/linux/${m[1]}`, import.meta.url)), m[1]);
});

test('the colours are the Android app’s', () => {
  const theme = read('qml/Theme.qml').toLowerCase();
  const kt = readFileSync(new URL('../../core/model/src/main/kotlin/xyz/mdhv/riverwip/model/TopicPalette.kt', import.meta.url), 'utf8');
  const rows = [...kt.matchAll(/Topic\.(\w+) to 0xFF([0-9A-F]{6})/g)];
  assert.equal(rows.length, 10);
  for (const [, topic, hex] of rows) assert.ok(theme.includes(`${topic === 'OTHER' ? 'general' : topic.toLowerCase()}: "#${hex.toLowerCase()}"`), topic);
  const tokens = readFileSync(new URL('../../core/design/src/main/kotlin/xyz/mdhv/riverwip/design/Tokens.kt', import.meta.url), 'utf8');
  for (const name of ['fieldRaised', 'paperField', 'paperInk', 'paperInkDim', 'inkPure']) {
    const hex = new RegExp(`val ${name} = ComposeColor\\(0xFF([0-9A-F]{6})\\)`).exec(tokens)[1].toLowerCase();
    assert.ok(theme.includes(`"#${hex}"`), name);
  }
});

test('small text is legible: 4.5 to 1 on every field', () => {
  const lum = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255).map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4)).reduce((a, c, i) => a + c * [0.2126, 0.7152, 0.0722][i], 0);
  const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((m, n) => n - m); return (x + 0.05) / (y + 0.05); };
  const theme = read('qml/Theme.qml');
  const dim = /inkDim: dark \? "(#\w+)" : "(#\w+)"/.exec(theme);
  const field = /color field: dark \? "(#\w+)" : \(mode === "white" \? "(#\w+)" : "(#\w+)"\)/.exec(theme);
  const raised = /color raised: dark \? "(#\w+)" : \(mode === "white" \? "(#\w+)" : "(#\w+)"\)/.exec(theme);
  assert.ok(ratio(dim[1], field[1]) >= 4.5 && ratio(dim[1], raised[1]) >= 4.5);
  for (const f of [field[2], field[3], raised[2], raised[3]]) assert.ok(ratio(dim[2], f) >= 4.5, f);
});
