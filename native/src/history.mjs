// Today in History: a few dated lines from Wikipedia's own "On this day". A port of
// TodayInHistory.kt and TodayInHistoryRepository.kt. Off until the reader turns it
// on, because it is the one thing asked for from somewhere they did not choose.

export const HISTORY_CREDIT = 'Wikipedia, CC BY-SA 4.0';
export const HISTORY_PAGE = 'https://en.wikipedia.org/wiki/Wikipedia:On_this_day';
const BASE = 'https://api.wikimedia.org/feed/v1/wikipedia/en/onthisday/selected';
const COUNT = 5;

const two = (n) => (n < 10 ? '0' : '') + n;
/** The day a time falls on here, as 2026-12-23. */
export function dayKey(ms) {
  const d = new Date(ms);
  return d.getFullYear() + '-' + two(d.getMonth() + 1) + '-' + two(d.getDate());
}
export function historyUrl(ms) {
  const d = new Date(ms);
  return BASE + '/' + two(d.getMonth() + 1) + '/' + two(d.getDate());
}

/** Takes out an aside that points at a picture this column does not show. */
export function cleanEvent(text) {
  return String(text || '').replace(/\s*\([^()]*\b(?:pictured|depicted|illustrated)\b[^()]*\)/gi, '').replace(/\s{2,}/g, ' ')
    .replace(/ \./g, '.').replace(/ ,/g, ',').trim();
}

/** Evenly spread over all the years there are, oldest first: the feed's own first few are all recent. */
export function historyColumn(events, count) {
  const n = count === undefined ? COUNT : count;
  if (n <= 0 || !events.length) return [];
  if (events.length > 1 && n === 1) return [events[0]];
  const old = (list) => list.slice().sort((a, b) => a.year - b.year);
  if (events.length <= n) return old(events);
  const picked = [];
  for (let i = 0; i < n; i++) {
    const at = Math.floor((i * (events.length - 1)) / (n - 1));
    if (picked.indexOf(at) < 0) picked.push(at);
  }
  return old(picked.map((i) => events[i]));
}

/** What came back, as [{ year, text, url }], or null when it is not that. */
export function parseHistory(body) {
  let all;
  try { all = JSON.parse(body).selected; } catch (e) { return null; }
  if (!Array.isArray(all)) return null;
  return all.map((e) => {
    const page = (e.pages || []).map((p) => p && p.content_urls && p.content_urls.desktop && p.content_urls.desktop.page).filter((u) => /^https:\/\//.test(u || ''))[0];
    return { year: e.year, text: cleanEvent(e.text), url: page || '' };
  }).filter((e) => typeof e.year === 'number' && e.text);
}
