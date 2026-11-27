package xyz.mdhv.riverwip.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class FlashDeskTest {

    private val now = 1_700_000_000_000L
    private val hour = 60L * 60 * 1000

    private fun item(id: String, source: String, title: String, ageHours: Long = 1, summary: String? = null) = Item(
        id = id,
        sourceId = source,
        canonicalUrl = "https://example.test/$id",
        title = title,
        publishedAt = now - ageHours * hour,
        fetchedAt = now,
        summary = summary,
    )

    @Test fun aStoryTwoSourcesCarryIsOnTheTickerWithBothSources() {
        val desk = FlashDesk.desk(
            listOf(
                item("a", "npr", "Supreme Court weighs asylum restrictions", ageHours = 3),
                item("b", "bbc", "Asylum restrictions reach the Supreme Court", ageHours = 1),
                item("c", "npr", "Local bakery wins regional award for sourdough"),
            ),
            now,
        )
        assertEquals(1, desk.ticker.size)
        val story = desk.ticker.single()
        assertEquals(2, story.carriedBy)
        assertEquals(listOf("npr", "bbc"), story.sourceIds)
        // The newest member leads, so a story "comes in" when its latest outlet runs it.
        assertEquals("b", story.lead.id)
    }

    @Test fun aStoryOnlyOneSourceRunsIsNeverOnTheTickerButIsInTheDeckAfterCorroboratedOnes() {
        val desk = FlashDesk.desk(
            listOf(
                item("solo", "npr", "Local bakery wins regional award for sourdough", ageHours = 1),
                item("a", "npr", "Supreme Court weighs asylum restrictions", ageHours = 5),
                item("b", "bbc", "Asylum restrictions reach the Supreme Court", ageHours = 6),
            ),
            now,
        )
        assertEquals(listOf("a"), desk.ticker.map { it.lead.id })
        assertEquals(2, desk.deck.size)
        assertEquals(2, desk.deck.first().carriedBy)
        assertEquals("solo", desk.deck.last().lead.id)
        assertEquals(2, desk.storyCount)
        assertEquals(2, desk.sourceCount)
    }

    @Test fun oneSourceRepeatingItselfIsNotCorroboration() {
        val desk = FlashDesk.desk(
            listOf(
                item("a", "npr", "Supreme Court weighs asylum restrictions", ageHours = 2),
                item("b", "npr", "Asylum restrictions reach the Supreme Court", ageHours = 1),
            ),
            now,
        )
        assertTrue(desk.ticker.isEmpty())
        assertEquals(2, desk.deck.size)
    }

    @Test fun storiesOlderThanADayOrDatedInTheFutureAreLeftOut() {
        val desk = FlashDesk.desk(
            listOf(
                item("fresh", "npr", "Fresh headline about the harvest festival", ageHours = 2),
                item("stale", "bbc", "Stale headline about last week's election", ageHours = 30),
                item("future", "dw", "Impossible headline dated far ahead", ageHours = -48),
            ),
            now,
        )
        assertEquals(listOf("fresh"), desk.deck.map { it.lead.id })
    }

    @Test fun tickerIsCappedAndOrderedByHowManySourcesCarriedIt() {
        val items = ArrayList<Item>()
        for (n in 1..14) {
            items += item("x$n-a", "s1", "Topicword$n alpha${n}word bravo${n}word headline", ageHours = n.toLong())
            items += item("x$n-b", "s2", "Topicword$n alpha${n}word bravo${n}word coverage", ageHours = n.toLong())
        }
        // One story carried by three sources must lead the ticker, not the newest.
        items += item("big-a", "s1", "Quakewordone quaketwoword tremor strikes", ageHours = 20)
        items += item("big-b", "s2", "Quakewordone quaketwoword tremor damage", ageHours = 21)
        items += item("big-c", "s3", "Quakewordone quaketwoword tremor aftermath", ageHours = 22)

        val desk = FlashDesk.desk(items, now)
        assertEquals(FlashDesk.TICKER_MAX, desk.ticker.size)
        assertEquals(3, desk.ticker.first().carriedBy)
    }

    @Test fun theDeckHasAnEnd() {
        val items = (1..60).map { n ->
            item("u$n", "s$n", "Uniqueaa$n uniquebb$n", ageHours = (n % 20).toLong() + 1)
        }
        val desk = FlashDesk.desk(items, now)
        assertEquals(FlashDesk.DECK_MAX, desk.deck.size)
        // The closing card's denominator is every story, not just the cards shown.
        assertEquals(60, desk.storyCount)
    }

    @Test fun nothingInTheWindowIsAnEmptyDesk() {
        assertEquals(FlashDesk.Desk.EMPTY, FlashDesk.desk(emptyList(), now))
        assertEquals(FlashDesk.Desk.EMPTY, FlashDesk.desk(listOf(item("old", "npr", "Ancient history headline here", ageHours = 100)), now))
    }

    @Test fun shortSummariesAreLeftAlone() {
        assertEquals("A short line.", FlashDesk.readable("A short line."))
        assertEquals("", FlashDesk.readable(null))
        assertEquals("", FlashDesk.readable("   "))
    }

    @Test fun markupIsStrippedFromSummaries() {
        assertEquals("Prices rose & fell.", FlashDesk.readable("<p>Prices rose &amp; fell.</p>"))
    }

    @Test fun aLongSummaryIsCutAtASentenceEndWhenThatKeepsHalf() {
        val first = (1..30).joinToString(" ") { "word$it" } + "."
        val second = (1..30).joinToString(" ") { "more$it" } + "."
        val cut = FlashDesk.readable("$first $second", maxWords = 40)
        assertEquals(first, cut)
    }

    @Test fun aLongSummaryWithNoUsefulSentenceEndIsCutAtTheWordLimitWithAnEllipsis() {
        val text = (1..80).joinToString(" ") { "word$it" }
        val cut = FlashDesk.readable(text, maxWords = 40)
        assertTrue(cut.endsWith("…"))
        assertEquals(40, cut.removeSuffix("…").split(' ').size)
    }

    @Test fun readingTimeIsRoundedToFiveSecondsAndNeverUnderFive() {
        assertEquals(5, FlashDesk.readSeconds("Two words"))
        // 40 words at 170 wpm is about 14 seconds, which rounds to 15.
        assertEquals(15, FlashDesk.readSeconds((1..40).joinToString(" ") { "w$it" }))
    }

    @Test fun theBriefingNamesTheLeadStoriesAndNothingElse() {
        val desk = FlashDesk.desk(
            listOf(
                item("a", "npr", "Supreme Court weighs asylum restrictions.", ageHours = 2, summary = "Justices heard arguments on Monday."),
                item("b", "bbc", "Asylum restrictions reach the Supreme Court", ageHours = 1),
                item("c", "npr", "Local bakery wins regional award for sourdough", ageHours = 3),
            ),
            now,
        )
        val text = FlashDesk.briefing(desk)
        assertTrue(text.startsWith("Asylum restrictions reach the Supreme Court."))
        assertTrue(text.contains("Local bakery wins regional award for sourdough."))
        assertEquals("", FlashDesk.briefing(FlashDesk.Desk.EMPTY))
    }
}
