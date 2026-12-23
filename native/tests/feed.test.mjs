import assert from 'node:assert/strict';
import test from 'node:test';
import { discoverFeeds, parseFeed, sourceId } from '../src/feed.mjs';

const NOW = Date.UTC(2026, 11, 22, 12);
const source = { id: 'src', url: 'https://news.example/feed.xml' };
const parse = (body) => parseFeed(body, source, NOW);

const rss = (item, extra = '') => `<?xml version="1.0"?><rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/" xmlns:dc="x" xmlns:content="y">
<channel><title>Example &amp; Co</title><image><title>not this</title><url>https://news.example/logo.png</url></image>${extra}<item>${item}</item></channel></rss>`;

test('RSS 2.0: the parts of a story', () => {
  const f = parse(rss(`<title><![CDATA[Votes &#8216;recounted&#8217; in <i>three</i> states]]></title><link> https://news.example/a?x=1&amp;y=2 </link>
    <dc:creator>A. Writer</dc:creator><pubDate>Tue, 22 Dec 2026 10:30:00 +0530</pubDate><category>Politics</category>
    <description>&lt;p&gt;Officials said&nbsp;so.&lt;/p&gt; &lt;a href="x"&gt;Continue reading →&lt;/a&gt;</description>
    <enclosure url="https://news.example/pod.mp3" type="audio/mpeg"/><media:thumbnail url="//img.example/t.jpg"/>`));
  assert.equal(f.title, 'Example & Co');
  const [i] = f.items;
  assert.equal(i.title, 'Votes ‘recounted’ in three states');
  assert.equal(i.link, 'https://news.example/a?x=1&y=2');
  assert.equal(i.author, 'A. Writer');
  assert.equal(i.publishedAt, Date.UTC(2026, 11, 22, 5));
  assert.equal(i.summary, 'Officials said so.');
  assert.equal(i.image, 'https://img.example/t.jpg');
  assert.deepEqual(i.categories, ['Politics']);
});

test('the fuller content:encoded is the article, the description stays the summary', () => {
  const [i] = parse(rss('<title>t</title><link>https://news.example/1</link><description>Short.</description><content:encoded><![CDATA[<p>Long.</p><img src="/p.png">]]></content:encoded>')).items;
  assert.equal(i.summary, 'Short.');
  assert.match(i.html, /Long/);
  assert.equal(i.image, 'https://news.example/p.png');
});

test('a guid stands in for a missing link only when it is one', () => {
  assert.equal(parse(rss('<title>t</title><guid>https://news.example/g</guid>')).items[0].link, 'https://news.example/g');
  assert.equal(parse(rss('<title>t</title><guid isPermaLink="false">tag:1</guid>')).items[0].link, '');
});

test('RDF puts its items beside the channel', () => {
  const f = parse('<rdf:RDF xmlns:rdf="r"><channel><title>DW</title></channel><item rdf:about="x"><title>One</title><link>https://dw.example/1</link><dc:date>2026-12-21T08:00:00Z</dc:date></item></rdf:RDF>');
  assert.equal(f.title, 'DW');
  assert.equal(f.items[0].publishedAt, Date.UTC(2026, 11, 21, 8));
});

test('Atom: alternate links, relative links, xhtml content', () => {
  const f = parse(`<feed xmlns="http://www.w3.org/2005/Atom"><title type="html">At&amp;amp;om</title><entry>
    <title>Two</title><link rel="self" href="/self"/><link rel="alternate" href="/two"/><updated>2026-12-22T01:02:03.456+01:00</updated>
    <author><name>B</name></author><content type="xhtml"><div xmlns="x"><p>Body &lt;safe&gt;</p></div></content></entry></feed>`);
  const [i] = f.items;
  assert.equal(f.title, 'At&om');
  assert.equal(i.link, 'https://news.example/two');
  assert.equal(i.summary, 'Body <safe>');
  assert.equal(i.publishedAt, Date.UTC(2026, 11, 22, 0, 2, 3));
});

test('JSON Feed', () => {
  const f = parse(JSON.stringify({ version: 'https://jsonfeed.org/version/1.1', title: 'J', items: [{ id: 1, url: 'https://j.example/1', title: 'One', content_html: '<p>Hi</p>', date_published: '2026-12-22T00:00:00Z', tags: ['Science'] }] }));
  assert.equal(f.items[0].summary, 'Hi');
  assert.deepEqual(f.items[0].categories, ['Science']);
});

test('what is not a feed is said to be not a feed, and nothing throws', () => {
  for (const bad of ['', '   ', '<html><body><p>Not found</p></body></html>', '{"error":1}', '[1]', 'plain words', '<', '<rss', '\u0000\u0001']) {
    const f = parse(bad);
    assert.ok(f === null || f.items.length === 0, JSON.stringify(bad));
  }
  assert.equal(parse('<html><head></head><body><article><p>x</p></article></body></html>'), null);
});

test('a feed cut off halfway still gives the stories it got to', () => {
  const whole = rss('<title>First</title><link>https://news.example/1</link>', '<item><title>Zero</title><link>https://news.example/0</link></item>');
  assert.equal(parse(whole.slice(0, whole.indexOf('First') + 5)).items[0].title, 'Zero');
});

test('dates that are missing or in the future are treated as now', () => {
  assert.equal(parse(rss('<title>t</title>')).items[0].publishedAt, NOW);
  assert.equal(parse(rss('<title>t</title><pubDate>Fri, 01 Jan 2100 00:00:00 GMT</pubDate>')).items[0].publishedAt, NOW);
});

test('links and pictures never point into the reader’s own network, and http becomes https', () => {
  const [i] = parse(rss('<title>t</title><link>http://news.example/a</link><media:content medium="image" url="http://192.168.1.1/x.jpg"/><media:thumbnail url="http://ok.example/y.jpg"/>')).items;
  assert.equal(i.link, 'https://news.example/a');
  assert.equal(i.image, 'https://ok.example/y.jpg');
  assert.equal(parse(rss('<title>t</title><link>javascript:alert(1)</link>')).items[0].link, '');
  assert.equal(parse(rss('<title>t</title><link>http://localhost:8080/admin</link>')).items[0].link, '');
});

test('a picture on a story its own feed marks as adult is dropped', () => {
  assert.equal(parse(rss('<title>t</title><media:rating>adult</media:rating><media:thumbnail url="https://ok.example/y.jpg"/>')).items[0].image, '');
});

test('a site address finds the feed the site declares, comments last', () => {
  const html = `<head><link rel="alternate" type="application/rss+xml" title="Comments" href="/comments/feed"><link rel='alternate' type='application/atom+xml' href='/feed'>
    <link rel="stylesheet" href="/x.css"><link rel="alternate" hreflang="fr" href="/fr"></head>`;
  assert.deepEqual(discoverFeeds(html, 'https://blog.example/post/1').map((f) => f.url), ['https://blog.example/feed', 'https://blog.example/comments/feed']);
});

test('ids are stable, and are the web reader’s', () => {
  assert.equal(sourceId('https://a.example/feed'), sourceId(' https://a.example/feed '));
  const a = parse(rss('<title>t</title><link>https://news.example/1</link>')).items[0].id;
  assert.equal(a, parse(rss('<title>t, corrected</title><link>https://news.example/1</link>')).items[0].id);
});
