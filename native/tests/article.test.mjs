// The pages in the Android app's ArticleExtractorTest.kt, read by this port.
// They are read out of that file, so a case added there is checked here too.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { extractArticle, isWholeStory, paragraphsFromFeed } from '../src/article.mjs';

const kt = readFileSync(new URL('../../core/data/src/test/kotlin/xyz/mdhv/riverwip/data/extract/ArticleExtractorTest.kt', import.meta.url), 'utf8');
const page = (name) => {
  const at = kt.indexOf(name);
  assert.ok(at >= 0, `${name} is still in ArticleExtractorTest.kt`);
  const from = kt.indexOf('"""', at) + 3;
  return extractArticle(kt.slice(from, kt.indexOf('"""', from)));
};

test('a clean article: body, title and byline, and none of the page around it', () => {
  const r = page('val cleanArticle');
  assert.equal(r.title, 'Government unveils new climate policy');
  assert.equal(r.byline, 'By A. Reporter');
  assert.equal(r.paragraphs.length, 3);
  assert.ok(r.paragraphs.every((p) => !/Copyright|Story A/.test(p)));
});

test('a paragraph that is mostly links is not writing', () => {
  const r = page('fun rejectsLinkHeavyParagraphs');
  assert.equal(r.paragraphs.length, 1);
  assert.match(r.paragraphs[0], /genuine paragraph/);
});

test('the container with most of the text wins', () => {
  const r = page('fun picksTheContainerWithMostGoodParagraphsWhenScattered');
  assert.equal(r.paragraphs.length, 3);
});

test('paragraphs each in a box of their own are still one article', () => {
  assert.equal(page('fun handlesEachParagraphWrappedInItsOwnContainer').paragraphs.length, 3);
});

test('old templates with nothing but divs', () => {
  assert.equal(page('fun fallsBackToBareDivsWhenNoSemanticMarkupExists').paragraphs.length, 2);
});

test('list items keep a bullet', () => {
  const r = page('fun listItemsAreKeptWithABulletMarker');
  assert.ok(r.paragraphs.some((p) => p.startsWith('•') && p.includes('First step')));
});

test('an embed widget’s printed code never reaches the reader', () => {
  const r = page('val articleWithEmbedWidget');
  assert.equal(r.paragraphs.length, 2);
  assert.ok(r.paragraphs.every((p) => !/iframe|Embed/.test(p)));
});

test('"Continue reading" glued to a real sentence is cut off it', () => {
  const r = page('fun trimsATrailingContinueReadingLinkGluedOntoARealParagraph');
  assert.equal(r.paragraphs.length, 2);
  assert.ok(r.paragraphs[0].endsWith('thousands of workers.'));
});

test('nothing usable gives nothing, and hostile pages do not hang or throw', () => {
  for (const bad of ['', 'not even html', '<p>short</p>', '<div>'.repeat(20000) + 'x'.repeat(100), '<p a="'.repeat(500), '</'.repeat(5000), '<script>' + 'x'.repeat(100000)]) {
    const t = Date.now();
    assert.ok(Array.isArray(extractArticle(bad).paragraphs));
    assert.ok(Date.now() - t < 2000, 'took too long');
  }
});

test('scripts and styles are never text', () => {
  const r = extractArticle(`<article><script>var a = "<p>${'evil '.repeat(20)}</p>";</script><style>p{}</style><p>${'Real sentence here. '.repeat(5)}</p></article>`);
  assert.equal(r.paragraphs.length, 1);
  assert.ok(!r.paragraphs[0].includes('evil'));
});

test('a feed’s own text becomes paragraphs, and only a long one counts as the whole story', () => {
  const p = paragraphsFromFeed('<p>One.</p><p>Two <b>bold</b>.</p><ul><li>Three</li></ul>Loose<br><br>tail<p>Read more</p>');
  assert.deepEqual(p, ['One.', 'Two bold.', '• Three', 'Loose tail']);
  assert.equal(isWholeStory(p), false);
  assert.equal(isWholeStory(['a'.repeat(400), 'b'.repeat(400), 'c'.repeat(400)]), true);
});
