// OPML in and out: a reader's list of sources is theirs to bring and to take.

import { hostOf, sourceId } from './feed.mjs';
import { findAll, parseMarkup, squash } from './markup.mjs';
import { checkTarget } from './net.mjs';

/** -> [{ id, url, title }], in file order and without repeats. Empty when the file is not OPML. */
export function parseOpml(xml) {
  const seen = {};
  return findAll(parseMarkup(String(xml || ''), false), (n) => n.tag === 'outline' && n.attrs.xmlurl)
    .map((n) => {
      const ok = checkTarget(n.attrs.xmlurl);
      return ok.ok ? { id: sourceId(ok.url), url: ok.url, title: squash(n.attrs.title || n.attrs.text) || hostOf(ok.url) } : null;
    })
    .filter((s) => s && !seen[s.id] && (seen[s.id] = true));
}

const escape = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
  .replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '');

export function writeOpml(sources) {
  const lines = sources.map((s) => '    <outline type="rss" text="' + escape(s.title) + '" title="' + escape(s.title) + '" xmlUrl="' + escape(s.url) + '"/>');
  return ['<?xml version="1.0" encoding="UTF-8"?>', '<opml version="2.0">', '  <head>', '    <title>Nooz sources</title>', '  </head>', '  <body>']
    .concat(lines, ['  </body>', '</opml>', '']).join('\n');
}
