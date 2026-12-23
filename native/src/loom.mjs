// The Loom's arithmetic, a port of DayLoomLayout.kt: one tube per topic, as wide
// at the top as its share of what flowed, pinched to nothing at the waist when none
// of it was read, and fanning out below by its share of what was. The screens only
// draw what this says, in a space 420 wide and 880 high.

import { TOPICS } from './topics.mjs';

export const W = 420;
export const H = 880;
export const WAIST = 520;
const MARGIN = 24;
const GAP = 9;
const FAN = 262;
const FAN_GAP = 24;
/** How far each curve's two handles reach down it, above the waist and below. */
export const EASE = [[0.5, 0.55], [0.55, 0.5]];

/** flow: [{ topic, flowed, opened }] -> { bands: [{ topic, flowed, read, stations: [{ y, x, w }] }], flowed, read }, in drawing order. */
export function weave(flow) {
  const by = {};
  (flow || []).forEach((f) => { by[f.topic] = f; });
  const entries = TOPICS.map((t) => by[t.key]).filter((f) => f && f.flowed > 0)
    .map((f) => ({ topic: f.topic, flowed: f.flowed, read: Math.max(0, Math.min(f.flowed, f.opened)) }));
  const flowed = entries.reduce((n, e) => n + e.flowed, 0);
  const read = entries.reduce((n, e) => n + e.read, 0);
  if (!flowed) return { bands: [], flowed: 0, read: 0 };

  const consumed = entries.filter((e) => e.read > 0).sort((a, b) => b.read - a.read);
  const widths = consumed.map((e) => (e.read / read) * FAN);
  let left = W / 2 - (widths.reduce((n, w) => n + w, 0) + FAN_GAP * Math.max(0, consumed.length - 1)) / 2;
  const foot = {};
  consumed.forEach((e, i) => {
    const t = consumed.length === 1 ? 0.5 : i / (consumed.length - 1);
    foot[e.topic] = { x: left + widths[i] / 2, w: widths[i], stem: -3 + t * 6, stemWidth: 1.5 + 2 * (e.read / consumed[0].read) };
    left += widths[i] + FAN_GAP;
  });

  const usable = W - MARGIN * 2 - GAP * (entries.length - 1);
  let cursor = MARGIN;
  const bands = entries.map((e) => {
    const w = Math.max(3, (e.flowed / flowed) * usable);
    const x = cursor + w / 2;
    cursor += w + GAP;
    const f = foot[e.topic];
    return {
      topic: e.topic, flowed: e.flowed, read: e.read,
      stations: f ? [{ y: 0, x, w }, { y: WAIST, x: W / 2 + f.stem, w: f.stemWidth }, { y: H, x: f.x, w: f.w }]
        : [{ y: 0, x, w }, { y: WAIST, x: W / 2 + ((x - W / 2) / (W / 2)) * 4, w: 0.5 }],
    };
  });
  // The unread first, then the read, the most read last and so on top.
  return { bands: bands.filter((b) => !b.read).concat(bands.filter((b) => b.read).sort((a, b) => a.read - b.read)), flowed, read };
}

/** The topic under a finger at (x, y) in the 420 by 880 space, or ''. */
export function topicAt(loom, x, y) {
  for (let n = loom.bands.length - 1; n >= 0; n--) {
    const s = loom.bands[n].stations;
    for (let i = 0; i + 1 < s.length; i++) {
      if (y < s[i].y || y > s[i + 1].y) continue;
      const t = (y - s[i].y) / (s[i + 1].y - s[i].y);
      const w = Math.max(12, s[i].w + (s[i + 1].w - s[i].w) * t);
      if (Math.abs(x - (s[i].x + (s[i + 1].x - s[i].x) * t)) <= w / 2) return loom.bands[n].topic;
    }
  }
  return '';
}

/** 0% only for nothing and 100% only for everything, so that a share never contradicts the count beside it. */
export function percent(part, whole) {
  if (whole <= 0 || part <= 0) return 0;
  if (part >= whole) return 100;
  return Math.min(99, Math.max(1, Math.round((part * 100) / whole)));
}

/**
 * What the Contrast view says of the same days: each topic's share of what flowed
 * against its share of what was read. order: flowed, read or gap.
 * -> { flowed, read, most, rows: [{ topic, flowed, read, flowedShare, readShare }], widest }
 */
export function contrast(flow, order) {
  const loom = weave(flow);
  const rows = loom.bands.map((b) => ({ topic: b.topic, flowed: b.flowed, read: b.read, flowedShare: percent(b.flowed, loom.flowed), readShare: percent(b.read, loom.read) }));
  const place = {};
  TOPICS.forEach((t, i) => { place[t.key] = i; });
  const by = { flowed: (r) => r.flowed, read: (r) => r.read, gap: (r) => r.flowed / Math.max(1, loom.flowed) - r.read / Math.max(1, loom.read) }[order || 'flowed'];
  rows.sort((a, b) => by(b) - by(a) || place[a.topic] - place[b.topic]);
  const most = rows.reduce((n, r) => Math.max(n, r.flowedShare, r.readShare), 1);
  const widest = loom.read ? rows.reduce((a, r) => (!a || r.flowedShare - r.readShare > a.flowedShare - a.readShare ? r : a), null) : null;
  return { flowed: loom.flowed, read: loom.read, most, rows, widest: widest && widest.flowedShare - widest.readShare > 8 ? widest : null };
}

/** 950, 10k, 12.3k, 2.5M. */
export function compact(count) {
  if (count < 1000) return String(count);
  const tenths = Math.floor(count / (count < 1000000 ? 100 : 100000));
  return Math.floor(tenths / 10) + (tenths % 10 ? '.' + (tenths % 10) : '') + (count < 1000000 ? 'k' : 'M');
}

/** The part of the world a source of this region writes from, as the Android app groups them. */
export function sector(region) {
  const r = String(region || '').toLowerCase();
  if (r === 'india') return 'south-asia';
  if (r === 'europe' || r === 'africa') return 'europe-africa';
  return r || 'global';
}

/**
 * The Loom out loud, for a reader who cannot see it: what flowed, topic by topic, the unread included, and what was read.
 * tr(key, args) gives the words in the reader's language.
 */
export function spoken(tr, loom, sources) {
  const from = sources === 1 ? tr('loom_source_one', [sources]) : tr('loom_source_many', [sources]);
  if (!loom.flowed) return tr('loom_nothing_flowed', [from]);
  const named = (list, n) => list.map((b) => tr('loom_topic_count', [tr('topic_' + b.topic), b[n]])).join(', ');
  const supply = loom.bands.slice().sort((a, b) => b.flowed - a.flowed);
  let flowed = tr('loom_flowed_named', [tr('loom_flowed', [loom.flowed, from]), named(supply.slice(0, 5), 'flowed')]);
  if (supply.length > 5) flowed += tr('loom_and_more_topics', [supply.length - 5]);
  const read = supply.filter((b) => b.read).sort((a, b) => b.read - a.read);
  return tr('loom_title') + ' ' + flowed + '. ' + (read.length ? tr('loom_read_some', [loom.read, named(read, 'read')]) : tr('loom_read_none')) + '.';
}
