// Feeds in, stories out: RSS 2.0, RSS 1.0 (RDF), Atom and JSON Feed. The rules
// match the Android app's FeedParser.kt and the web reader's feeds.js, so a
// source reads the same wherever Nooz runs.

import { stripTrailingBoilerplate } from '../../web/js/articleBoilerplate.js';
import { parseDate } from './dates.mjs';
import { child, children, find, findAll, local, parseMarkup, plain, rawText, unescapeEntities } from './markup.mjs';
import { checkTarget, parseUrl, resolveUrl } from './net.mjs';

const val = (node) => rawText(node).trim();
const attr = (node, name) => (node && node.attrs[name] !== undefined ? node.attrs[name].trim() : '');
const first = (list) => { for (const x of list) if (x) return x; return ''; };

/** Same recipe as the web reader (djb2, base 36), so an id means the same story in both. */
export function hash(s) {
  let h = 5381;
  for (let i = 0; i < s.length; i++) h = (h * 33 + s.charCodeAt(i)) | 0;
  return (h >>> 0).toString(36);
}
export const sourceId = (url) => 's' + hash(String(url).trim());
const itemId = (source, link, title) => hash(source + '\u0000' + (link || title));

const summaryOf = (html) => stripTrailingBoilerplate(plain(html)) || '';

function safeImage(url, base) {
  const full = resolveUrl(base, unescapeEntities(url || ''));
  if (!full) return '';
  const ok = checkTarget(full);
  return ok.ok ? ok.url : '';
}

function imageOf(node, html, base) {
  const enclosure = children(node, 'enclosure').concat(children(node, 'link').filter((l) => attr(l, 'rel') === 'enclosure'))
    .filter((e) => /^image\//i.test(attr(e, 'type')))[0];
  const thumb = findAll(node, (n) => local(n) === 'thumbnail' && attr(n, 'url'))[0];
  const media = findAll(node, (n) => n.tag.indexOf('media:') === 0 && local(n) === 'content' && attr(n, 'url')
    && (attr(n, 'medium') === 'image' || /^image\//i.test(attr(n, 'type')) || /\.(jpe?g|png|webp)(\?|$)/i.test(attr(n, 'url'))))[0];
  const inline = /<img\b[^>]*\bsrc\s*=\s*["']([^"']+)["']/i.exec(html || '');
  return first([
    enclosure && safeImage(attr(enclosure, 'url') || attr(enclosure, 'href'), base),
    media && safeImage(attr(media, 'url'), base),
    thumb && safeImage(attr(thumb, 'url'), base),
    inline && safeImage(inline[1], base),
  ]);
}

/** Only what the source's own feed says about itself, never a judgement of ours. */
function declaredExplicit(node) {
  return /^adult$/i.test(val(child(node, 'rating'))) || /^(true|yes)$/i.test(val(child(node, 'explicit')));
}

function finish(source, raw, now) {
  const title = plain(raw.title);
  if (!title && !raw.link) return null;
  const ok = raw.link ? checkTarget(raw.link) : { ok: false };
  const link = ok.ok ? ok.url : '';
  // A date in the future is a mistake or a trick to stay on top of the list.
  const at = raw.date === null || raw.date > now + 3600000 ? now : raw.date;
  return {
    id: itemId(source.id, raw.link, title),
    sourceId: source.id,
    title: title || link,
    link,
    author: plain(raw.author),
    publishedAt: at,
    summary: summaryOf(raw.summary),
    html: raw.html || '',
    image: raw.explicit ? '' : raw.image,
    categories: raw.categories,
  };
}

function parseXml(body, source, now) {
  const root = parseMarkup(body, false);
  const top = root.kids.filter((k) => k.tag)[0];
  if (!top || ['rss', 'rdf', 'feed', 'channel'].indexOf(local(top)) < 0) return null;
  const channel = child(top, 'channel') || top;
  const entries = findAll(top, (n) => local(n) === 'entry');
  const rss = findAll(top, (n) => local(n) === 'item');
  const atom = entries.length > 0 && rss.length === 0;

  const items = (atom ? entries : rss).map((n) => {
    if (atom) {
      const links = children(n, 'link').filter((l) => attr(l, 'href'));
      const chosen = links.filter((l) => attr(l, 'rel') === 'alternate')[0] || links.filter((l) => !attr(l, 'rel'))[0] || links[0];
      const content = child(n, 'content');
      // xhtml content is real markup, not text: there it is the tree that holds the prose.
      const html = content && content.kids.some((k) => k.tag) ? serialize(content) : val(content);
      const summary = val(child(n, 'summary'));
      return {
        title: val(child(n, 'title')), link: resolveUrl(source.url, attr(chosen, 'href')) || '',
        date: parseDate(val(child(n, 'published')) || val(child(n, 'updated'))),
        author: val(child(n, 'author') && child(child(n, 'author'), 'name')),
        summary: summary || html, html: html || summary,
        image: imageOf(n, html || summary, source.url), explicit: declaredExplicit(n),
        categories: children(n, 'category').map((c) => attr(c, 'label') || attr(c, 'term')).filter((c) => c),
      };
    }
    const guid = children(n, 'guid').filter((g) => attr(g, 'ispermalink') !== 'false')[0];
    const encoded = val(child(n, 'encoded'));
    const description = val(child(n, 'description'));
    return {
      title: val(child(n, 'title')), link: resolveUrl(source.url, first(children(n, 'link').map(val)) || val(guid)) || '',
      date: parseDate(val(child(n, 'pubdate')) || val(child(n, 'date'))),
      author: val(child(n, 'creator')) || val(child(n, 'author')),
      summary: description || encoded, html: encoded || description,
      image: imageOf(n, encoded || description, source.url), explicit: declaredExplicit(n),
      categories: children(n, 'category').concat(children(n, 'subject')).map(val).filter((c) => c),
    };
  });
  return { title: plain(val(child(channel, 'title'))), items: items.map((r) => finish(source, r, now)).filter((x) => x) };
}

function serialize(node) {
  if (node.text !== undefined) return node.text.replace(/&/g, '&amp;').replace(/</g, '&lt;');
  const inner = node.kids.map(serialize).join('');
  const src = node.attrs.src ? ' src="' + node.attrs.src.replace(/"/g, '&quot;') + '"' : '';
  return '<' + local(node) + src + '>' + inner + '</' + local(node) + '>';
}

function parseJson(body, source, now) {
  let doc;
  try { doc = JSON.parse(body); } catch (e) { return null; }
  if (!doc || !Array.isArray(doc.items) || String(doc.version || '').indexOf('jsonfeed.org') < 0) return null;
  const items = doc.items.filter((i) => i && typeof i === 'object').map((i) => ({
    title: String(i.title || ''), link: resolveUrl(source.url, String(i.url || i.external_url || '')) || '',
    date: parseDate(i.date_published || i.date_modified),
    author: String((i.authors && i.authors[0] && i.authors[0].name) || (i.author && i.author.name) || ''),
    summary: String(i.summary || i.content_text || i.content_html || ''), html: String(i.content_html || i.content_text || ''),
    image: safeImage(i.image || i.banner_image, source.url), explicit: false,
    categories: (Array.isArray(i.tags) ? i.tags : []).map(String),
  }));
  return { title: plain(String(doc.title || '')), items: items.map((r) => finish(source, r, now)).filter((x) => x) };
}

/** -> { title, items } or null when [body] is not a feed. Never throws. */
export function parseFeed(body, source, now) {
  const s = String(body || '').replace(/^[\ufeff\s]+/, '');
  if (!s) return null;
  try {
    return s.charAt(0) === '{' ? parseJson(s, source, now) : parseXml(s, source, now);
  } catch (e) {
    return null;
  }
}

/** The feeds a web page says it has, most likely first: what "paste a site address" needs. */
export function discoverFeeds(html, pageUrl) {
  const seen = {};
  return findAll(parseMarkup(html, true), (n) => n.tag === 'link' && /(^|\s)alternate(\s|$)/i.test(attr(n, 'rel'))
    && /(rss|atom|feed\+json|rdf)/i.test(attr(n, 'type')))
    .map((n) => ({ url: resolveUrl(pageUrl, attr(n, 'href')), title: plain(attr(n, 'title')) }))
    .filter((f) => f.url && checkTarget(f.url).ok && !seen[f.url] && (seen[f.url] = true))
    // A site's comments feed is nearly always declared second and never what was meant.
    .sort((a, b) => Number(/comments/i.test(a.url + a.title)) - Number(/comments/i.test(b.url + b.title)));
}

export const hostOf = (url) => { const u = parseUrl(url); return u ? u.host.replace(/^www\./, '') : ''; };
export { find };
