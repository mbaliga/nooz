// The slow part, reading what came back, as jobs that hold only plain data so
// they can cross to a worker thread and back.

import { extractArticle, isWholeStory, paragraphsFromFeed } from './article.mjs';
import { discoverFeeds, parseFeed } from './feed.mjs';
import { classify } from './topics.mjs';

/** feed -> { title, items } or null; page -> paragraphs; discover -> [{ url, title }]. Never throws. */
export function work(job) {
  try {
    if (job.kind === 'page') return extractArticle(job.body).paragraphs;
    if (job.kind === 'discover') return discoverFeeds(job.body, job.url);
    const feed = parseFeed(job.body, job.source, job.now);
    if (!feed) return null;
    return {
      title: feed.title,
      items: feed.items.map((i) => {
        const text = paragraphsFromFeed(i.html);
        return {
          id: i.id, title: i.title, link: i.link, author: i.author, publishedAt: i.publishedAt, summary: i.summary, image: i.image,
          topic: classify(i.title, i.summary, i.categories),
          // Only when the feed carried the whole story: a teaser would stop the page from being fetched.
          paragraphs: isWholeStory(text) ? text : [],
        };
      }),
    };
  } catch (e) {
    // Not expected. Said in the app's own log, on the device, so that it can be found.
    if (typeof console !== 'undefined') console.warn('Nooz could not read a ' + job.kind + ': ' + e + '\n' + (e && e.stack));
    return job.kind === 'feed' ? null : [];
  }
}
