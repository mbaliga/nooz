// What goes where on the front page. The rule is short enough to say: the lead is
// the newest story that has a picture, looked for among the newest six; below it
// the newest story from each of the next few sources; then the topics, each in
// order of time. Nothing is ranked by what anyone read, and the page ends.

import { TOPICS } from './topics.mjs';

const LOOK_FOR_PICTURE = 6;

/**
 * stories: newest first. options: { pictures, seconds, each }.
 * -> { lead, seconds: [...], sections: [{ topic, total, stories: [...] }], shown, total }, or null for no stories.
 */
export function frontPage(stories, options) {
  const o = options || {};
  const wanted = o.seconds === undefined ? 3 : o.seconds;
  const each = o.each || 4;
  if (!stories || !stories.length) return null;

  const pictured = o.pictures === false ? undefined : stories.slice(0, LOOK_FOR_PICTURE).filter((s) => s.image)[0];
  const lead = pictured || stories[0];
  const used = {};
  used[lead.id] = true;

  const seconds = [];
  const sources = {};
  sources[lead.sourceId] = true;
  const take = (s) => { used[s.id] = true; sources[s.sourceId] = true; seconds.push(s); };
  stories.forEach((s) => { if (seconds.length < wanted && !used[s.id] && !sources[s.sourceId]) take(s); });
  // With fewer sources than places, the newest fill what is left.
  stories.forEach((s) => { if (seconds.length < wanted && !used[s.id]) take(s); });
  seconds.sort((a, b) => b.publishedAt - a.publishedAt);

  let shown = 1 + seconds.length;
  const sections = [];
  TOPICS.forEach((t) => {
    const all = stories.filter((s) => s.topic === t.key);
    const rest = all.filter((s) => !used[s.id]).slice(0, each);
    if (!rest.length) return;
    shown += rest.length;
    sections.push({ topic: t.key, total: all.length, stories: rest });
  });
  return { lead, seconds, sections, shown, total: stories.length };
}

/** Lays the sections into columns, each next one where there is most room. -> [[section, ...], ...] */
export function inColumns(sections, count) {
  const columns = [];
  const heights = [];
  for (let i = 0; i < count; i++) { columns.push([]); heights.push(0); }
  sections.forEach((s) => {
    let to = 0;
    heights.forEach((h, i) => { if (h < heights[to]) to = i; });
    columns[to].push(s);
    heights[to] += 1 + s.stories.length * 2;
  });
  return columns;
}
