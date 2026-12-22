// The writing on a page, without the page. A port of the Android app's
// ArticleExtractor.kt: same containers, same scoring, same limits, checked
// against the same pages (article.test.mjs).

import { stripTrailingBoilerplate } from '../../web/js/articleBoilerplate.js';
import { each, find, findAll, parseMarkup, text } from './markup.mjs';

const MIN_PARAGRAPH = 40;
const MAX_LINK_DENSITY = 0.3;
const DROP = { script: 1, style: 1, noscript: 1, iframe: 1, form: 1, svg: 1, nav: 1, header: 1, footer: 1, aside: 1, button: 1, input: 1, select: 1, textarea: 1, label: 1, template: 1 };
const BLOCK = { p: 1, div: 1, ul: 1, ol: 1, li: 1, table: 1, blockquote: 1, section: 1, article: 1, header: 1, footer: 1, nav: 1, figure: 1, form: 1, aside: 1, h1: 1, h2: 1, h3: 1, h4: 1, h5: 1, h6: 1 };
const CONTAINER_CLASSES = ['article-body', 'article__body', 'articleBody', 'article-content', 'post-content', 'entry-content', 'story-body', 'story-content'];

// Markup that arrived as visible text: a share widget printing its own embed code.
const PRINTED_MARKUP = /<\s*\/?\s*(iframe|script|embed|object|video|audio|img|source|div|span|table|form|input|textarea|button|a|p|br|hr|blockquote|code|pre|style|link|meta)\b[^<>]*>/i;

const hasClass = (n, name) => (' ' + (n.attrs.class || '').replace(/\s+/g, ' ') + ' ').indexOf(' ' + name + ' ') >= 0;

function prune(node) {
  node.kids = node.kids.filter((k) => !(k.tag && DROP[k.tag]));
  node.kids.forEach((k) => { if (k.tag) prune(k); });
}

const linkDensity = (n, length) => findAll(n, (a) => a.tag === 'a').reduce((sum, a) => sum + text(a).length, 0) / length;

function isGood(n) {
  const t = text(n);
  if (t.length < MIN_PARAGRAPH || PRINTED_MARKUP.test(t) || !stripTrailingBoilerplate(t)) return false;
  return linkDensity(n, t.length) < MAX_LINK_DENSITY;
}

const candidates = (scope) => findAll(scope, (n) => n.tag === 'p' || n.tag === 'blockquote' || n.tag === 'li')
  // A list item or quotation that wraps paragraphs is already counted through them.
  .filter((n) => n.tag === 'p' || !find(n, (k) => k.tag === 'p'));

function paragraph(n) {
  const t = stripTrailingBoilerplate(text(n));
  return t && n.tag === 'li' ? '\u2022  ' + t : t;
}

function within(node, scope) {
  for (let n = node.up; n; n = n.up) if (n === scope) return true;
  return false;
}

/** -> { title, byline, paragraphs }. No paragraphs means the page gave nothing worth reading. Never throws. */
export function extractArticle(html) {
  try {
    return extract(html);
  } catch (e) {
    return { title: '', byline: '', paragraphs: [] };
  }
}

function extract(html) {
  const doc = parseMarkup(html, true);
  const pageTitle = find(doc, (n) => n.tag === 'title');
  const metaAuthor = find(doc, (n) => n.tag === 'meta' && /^author$/i.test(n.attrs.name || '') && n.attrs.content);
  prune(doc);
  const h1 = find(doc, (n) => n.tag === 'h1');
  const by = find(doc, (n) => n.attrs.rel === 'author' || hasClass(n, 'byline') || hasClass(n, 'author'));
  const title = (h1 && text(h1)) || (pageTitle && text(pageTitle)) || '';
  const byline = (by && text(by)) || (metaAuthor && metaAuthor.attrs.content.trim()) || '';

  const scopes = [(n) => /(^|\s)articleBody(\s|$)/.test(n.attrs.itemprop || '')]
    .concat(CONTAINER_CLASSES.map((c) => (n) => hasClass(n, c)), [(n) => n.tag === 'article', (n) => n.tag === 'main']);
  for (const test of scopes) {
    const scope = find(doc, test);
    const good = scope ? candidates(scope).filter(isGood) : [];
    if (good.length) return { title, byline, paragraphs: good.map(paragraph).filter((p) => p) };
  }

  let good = candidates(doc).filter(isGood);
  if (!good.length) {
    good = findAll(doc, (n) => n.tag === 'div' && !n.kids.some((k) => k.tag && BLOCK[k.tag])).filter(isGood);
  }
  // The container holding the most good text wins. The grandparent gets half a
  // point, because many templates wrap every paragraph in a box of its own.
  const scored = [];
  const credit = (n, points) => {
    if (!n) return;
    const known = scored.filter((s) => s.node === n)[0];
    if (known) known.score += points; else scored.push({ node: n, score: points });
  };
  good.forEach((n) => { credit(n.up, 1); credit(n.up && n.up.up, 0.5); });
  const best = scored.reduce((a, b) => (!a || b.score > a.score ? b : a), null);
  if (best) good = good.filter((n) => within(n, best.node));
  return { title, byline, paragraphs: good.map(paragraph).filter((p) => p) };
}

/**
 * Paragraphs from the text a feed ships inside itself. Looser than a page: this
 * is all article already, so short lines are kept, and it is only treated as the
 * whole story when there is enough of it to be one.
 */
export function paragraphsFromFeed(html) {
  if (!html) return [];
  const doc = parseMarkup(html, true);
  prune(doc);
  const out = [];
  let run = '';
  const flush = () => {
    const t = stripTrailingBoilerplate(run.replace(/[\s\u00a0]+/g, ' ').trim());
    if (t && !PRINTED_MARKUP.test(t)) out.push(t);
    run = '';
  };
  const walk = (n) => {
    for (const k of n.kids) {
      if (k.text !== undefined) run += k.text;
      else if (k.tag === 'br') run += /\s*$/.exec(run)[0].indexOf('\n') >= 0 ? '' : '\n';
      else if (BLOCK[k.tag]) {
        flush();
        if (k.tag === 'li' && !find(k, (x) => x.tag === 'p')) run = '\u2022  ';
        walk(k);
        flush();
      } else walk(k);
    }
  };
  walk(doc);
  flush();
  return out.filter((p) => p !== '\u2022');
}

const FULL_STORY_CHARS = 900;
export const isWholeStory = (paragraphs) => paragraphs.length >= 3 && paragraphs.reduce((n, p) => n + p.length, 0) >= FULL_STORY_CHARS;

export const readingMinutes = (paragraphs) => Math.max(1, Math.round(paragraphs.join(' ').split(/\s+/).length / 230));
export { each };
