import QtQuick 2.12
import QtTest 1.2
import "../build/linux/build/nooz.js" as Core

// The core on Qt's own JavaScript engine, piece by piece: tests/ runs all of it on
// Node, and this says which piece Qt reads differently.
TestCase {
    name: "Core"
    readonly property var n: Core.Nooz
    readonly property string rss: "<?xml version='1.0'?><rss version='2.0'><channel><title>One &amp; Only</title><item><title><![CDATA[A <b>bold</b> vote]]></title>"
        + "<link>https://one.example/a</link><description>&lt;p&gt;Dek &#8217;s&lt;/p&gt;</description><pubDate>Tue, 22 Dec 2026 10:30:00 +0530</pubDate><category>World News</category></item></channel></rss>"

    function test_entities() { compare(n.unescapeEntities("a &amp; b &#8217; &#x2019; &nope;"), "a & b \u2019 \u2019 &nope;") }
    function test_markup() {
        var t = n.parseMarkup("<a x='1' y=\"2\" z><!-- c --><b>t</b></a><c/>", false)
        compare(t.kids.length, 2)
        compare(t.kids[0].tag, "a")
        compare(t.kids[0].attrs.x + t.kids[0].attrs.y, "12")
        compare(t.kids[0].kids[0].kids[0].text, "t")
    }
    function test_markup_html() { compare(n.text(n.parseMarkup("<p>one<p>two<script>if (a<b) x()</script><ul><li>three<li>four</ul>", true)), "one two three four") }
    function test_plain() { compare(n.plain("A <b>bold</b>&nbsp;claim"), "A bold claim") }
    function test_dates() { compare(n.parseDate("Tue, 22 Dec 2026 10:30:00 +0530"), Date.UTC(2026, 11, 22, 5)); compare(n.parseDate("2026-12-22T05:00:00Z"), Date.UTC(2026, 11, 22, 5)) }
    function test_links() { compare(n.resolveUrl("https://a.example/x/y", "../z?q=1"), "https://a.example/z?q=1"); compare(n.checkTarget("a.example/f").url, "https://a.example/f") }
    function test_topics() { compare(n.classify("Parliament votes", "", []), "politics"); compare(n.classify("x", "", ["Sports"]), "sport") }
    function test_paragraphs() { compare(n.paragraphsFromFeed("<p>One</p><p>Two</p>").length, 2) }
    function test_feed() {
        var f = n.parseFeed(rss, { id: "s", url: "https://one.example/feed" }, Date.UTC(2026, 11, 22, 12))
        compare(f.title, "One & Only")
        compare(f.items.length, 1)
        compare(f.items[0].title, "A bold vote")
        compare(f.items[0].summary, "Dek \u2019s")
    }
    function test_work() {
        var f = n.work({ kind: "feed", body: rss, source: { id: "s", url: "https://one.example/feed" }, now: Date.UTC(2026, 11, 22, 12) })
        verify(f !== null)
        compare(f.items[0].topic, n.classify("A bold vote", "", ["World News"]))
    }
    function test_article() {
        var p = ""
        for (var i = 0; i < 5; i++) p += "<p>This is paragraph " + i + ", and it is long enough to be taken for part of an article.</p>"
        compare(n.extractArticle("<html><body><nav><a>Home</a></nav><article>" + p + "</article></body></html>").paragraphs.length, 5)
    }
    function test_opml() { compare(n.parseOpml(n.writeOpml([{ url: "https://a.example/f", title: "A & B" }]))[0].title, "A & B") }
}
