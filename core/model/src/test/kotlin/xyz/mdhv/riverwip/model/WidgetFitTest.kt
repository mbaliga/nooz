package xyz.mdhv.riverwip.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** What a widget leaves out where its words don't fit, so that no name, date or count is cut in the middle. */
class WidgetFitTest {

    private val coverage = SummaryText(
        name = "Coverage and breadth",
        full = "8 of your 12 sources: 67%, 415 flowed · 23 read",
        terse = "67% · 12 sources",
        alone = "Coverage, 67% · 12 sources",
        standsAlone = true,
    )

    @Test fun linesAreCountedByWholeWords() {
        assertEquals(1, TextFit.lines("Clippings", 12f, 104f))
        assertEquals(2, TextFit.lines("Headlines from your sources", 12f, 104f))
        assertEquals(1, TextFit.lines("Headlines from your sources", 12f, 226f))
        assertTrue(TextFit.lines("Headlines from your sources", 12f, 104f, 1.5f) > 2)
        // A word wider than the line would be broken.
        assertTrue(TextFit.wordsFit("30 December", 14f, 104f))
        assertFalse(TextFit.wordsFit("30 December", 14f, 72f, 1.5f))
    }

    @Test fun chineseAndJapaneseWrapInsideAWord() {
        assertEquals(2, TextFit.lines("今日の歴史のなかの出来", 12f, 104f))
        assertTrue(TextFit.wordsFit("今日の歴史のなかの出来", 12f, 104f))
    }

    @Test fun theSummaryKeepsItsFullWordsWhereTheyFit() {
        assertEquals(SummaryFit.Words.FULL, WidgetFit.summary(coverage, wide = true, heightDp = 102f, fontScale = 1f).words)
        assertEquals(SummaryFit.Words.FULL, WidgetFit.summary(coverage, wide = false, heightDp = 140f, fontScale = 1f).words)
    }

    @Test fun theSummaryGivesUpWordsRatherThanCutThem() {
        // One landscape row, two cells wide: only a few words fit, and they name what they count.
        val low = WidgetFit.summary(coverage, wide = false, heightDp = 60f, fontScale = 1.5f)
        assertEquals(SummaryFit.Words.TERSE, low.words)
        assertEquals(0, low.nameLines)
    }

    @Test fun aHeadlineMayEndEarlySoItKeepsTheRoom() {
        val headline = SummaryText("Headlines from your sources", "A very long headline ".repeat(12), open = true)
        val cell = WidgetFit.summary(headline, wide = false, heightDp = 102f, fontScale = 1f)
        assertEquals(SummaryFit.Words.FULL, cell.words)
        assertTrue(cell.textLines >= 2)
        assertEquals(0, WidgetFit.summary(headline, wide = false, heightDp = 102f, fontScale = 1.5f).nameLines)
    }

    @Test fun theSummaryNeverNeedsMoreHeightThanItIsOfferedAt() {
        for (scale in listOf(1f, 1.3f, 1.5f, 2f)) for (wide in listOf(false, true)) for (height in WidgetFit.summaryHeights(wide, scale).drop(1)) {
            val fit = WidgetFit.summary(coverage, wide, height, scale)
            val needs = WidgetSizing.TINY_PADDING + (fit.nameLines * WidgetSizing.LINE_SMALL + fit.textLines * WidgetSizing.LINE_BODY) * scale
            assertTrue("$height at $scale needs $needs", needs <= height + 0.1f || fit.textLines == 1)
        }
    }

    @Test fun aNarrowRowKeepsItsNameAndItsEndMarkWhole() {
        val fits = WidgetFit.narrowRow(
            "Headlines from your sources", null, false, "End · the newest 1 from your 12 sources", true, listOf(2, 3, 5), 1f,
        )
        assertTrue(fits.all { it.name == 2 && it.footer >= 2 })
        assertEquals(fits.map { it.heightDp }.sorted(), fits.map { it.heightDp })
        // At 2x2 (220dp) the headline has at least two lines.
        assertTrue(fits.last { it.heightDp <= 220f }.rowTitle >= 2)
    }

    @Test fun anEarlierDaysDateIsKeptAtEveryHeight() {
        val today = WidgetFit.narrowRow("Today in History", "December 30", false, "Wikipedia · CC BY-SA 4.0", false, listOf(3, 5), 1f)
        val earlier = WidgetFit.narrowRow("Today in History", "From December 29", true, "Wikipedia · CC BY-SA 4.0", false, listOf(3, 5), 1f)
        assertEquals(0, today.first().aside)
        assertTrue(earlier.all { it.aside > 0 })
    }

    @Test fun healthTwoCellsWideHasALineForEveryCount() {
        val counts = "▲ Last fetch failed: 2  ◆ Asked Nooz to slow down: 1  ○ Not checked yet: 1"
        val fit = WidgetFit.narrowHealth("Source health", "8 / 12 sources", counts, "As of Dec 30, 12:00 PM", 1f).single()
        assertEquals(TextFit.lines(counts, 12f, WidgetFit.NARROW_TEXT), fit.rowMeta)
        assertTrue(fit.heightDp <= 220f)
    }

    @Test fun aNarrowNumberOffersItselfWithAndWithoutItsTime() {
        val (short, whole) = WidgetFit.narrowFigure(WidgetTemplate.STAT, "Coverage and breadth", null, "8 of your 12 sources", "As of Dec 30, 12:00 PM", 1f)
        assertEquals(0, short.footer)
        assertEquals(2, whole.footer)
        assertTrue(whole.heightDp > short.heightDp)
    }
}
