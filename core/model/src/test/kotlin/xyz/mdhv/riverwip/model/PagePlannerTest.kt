package xyz.mdhv.riverwip.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class PagePlannerTest {

    /** Wraps at [width] characters, each line [height] tall: enough to exercise the page breaks. */
    private class Fixed(private val text: String, private val width: Int, private val height: Float) : PagePlanner.Lines {
        override val count: Int = if (text.isEmpty()) 0 else (text.length + width - 1) / width
        override fun top(line: Int) = line * height
        override fun bottom(line: Int) = (line + 1) * height
        override fun start(line: Int) = line * width
        override fun end(line: Int) = minOf(text.length, (line + 1) * width)
    }

    private fun plan(
        paragraphs: List<String>,
        firstCapacity: Float = 40f,
        capacity: Float = 40f,
        gap: Float = 5f,
        minFirstBody: Float = 20f,
        width: Int = 10,
    ) = PagePlanner.plan(paragraphs, firstCapacity, capacity, gap, minFirstBody) { Fixed(it, width, 10f) }

    private fun joined(pages: List<List<PagePlanner.Slice>>) = pages.flatten().joinToString("") { it.text }

    @Test fun aShortParagraphIsOneSliceOnTheFirstPage() {
        val pages = plan(listOf("0123456789012345"))
        assertEquals(1, pages.size)
        assertEquals(listOf(PagePlanner.Slice("0123456789012345", true)), pages.first())
    }

    @Test fun aLongParagraphCarriesOnAtTheTopOfTheNextPageAndNeverLosesText() {
        // 12 lines of 10 characters, 4 lines to a page.
        val text = (0 until 12).joinToString("") { n -> n.toString().padStart(2, '0').repeat(5) }
        val pages = plan(listOf(text))
        assertEquals(3, pages.size)
        assertEquals(text, joined(pages))
        assertEquals(listOf(false), pages[0].map { it.endsParagraph })
        assertEquals(listOf(false), pages[1].map { it.endsParagraph })
        assertEquals(listOf(true), pages[2].map { it.endsParagraph })
    }

    @Test fun aLineIsNeverCutInHalf() {
        val text = (0 until 7).joinToString("") { "abcdefghi${it}" }
        val pages = plan(listOf(text))
        for (slice in pages.flatten()) {
            // Every slice but the last is whole 10-character lines.
            if (!slice.endsParagraph) assertEquals(0, slice.text.length % 10)
        }
        assertEquals(text, joined(pages))
    }

    @Test fun theGapBetweenParagraphsCountsAgainstThePage() {
        // Each paragraph is 2 lines (20 of 40). After the first and its 5 gap, 15 is left:
        // one line of the second fits, then it carries over to the next page.
        val pages = plan(listOf("a".repeat(20), "b".repeat(20)), firstCapacity = 40f, capacity = 40f, gap = 5f)
        assertEquals(2, pages.size)
        assertEquals(listOf("a".repeat(20), "b".repeat(10)), pages[0].map { it.text })
        assertEquals(listOf(true, false), pages[0].map { it.endsParagraph })
        assertEquals(listOf("b".repeat(10)), pages[1].map { it.text })
        assertEquals(listOf(true), pages[1].map { it.endsParagraph })
    }

    @Test fun aBigGapPushesTheNextParagraphToANewPage() {
        // A 35 gap leaves 5 after the first paragraph, which is less than one 10-high line.
        val pages = plan(listOf("a".repeat(20), "b".repeat(20)), firstCapacity = 40f, capacity = 40f, gap = 15f)
        assertEquals(2, pages.size)
        assertEquals(listOf("a".repeat(20)), pages[0].map { it.text })
        assertEquals(listOf("b".repeat(20)), pages[1].map { it.text })
    }

    @Test fun whenTheHeadlineLeavesTooLittleRoomTheBodyStartsOnPageTwo() {
        val pages = plan(listOf("a".repeat(20)), firstCapacity = 10f, minFirstBody = 20f)
        assertEquals(2, pages.size)
        assertTrue(pages[0].isEmpty())
        assertEquals("a".repeat(20), pages[1].single().text)
    }

    @Test fun theFirstPageUsesItsOwnCapacity() {
        // 6 lines; the first page has room for 2, later pages for 4.
        val pages = plan(listOf("x".repeat(60)), firstCapacity = 20f, capacity = 40f, minFirstBody = 10f)
        assertEquals(2, pages.size)
        assertEquals(20, pages[0].single().text.length)
        assertEquals(40, pages[1].single().text.length)
    }

    @Test fun aLineTallerThanAPageStillAdvances() {
        val pages = PagePlanner.plan(listOf("abcdef"), firstCapacity = 5f, capacity = 5f, gap = 0f, minFirstBody = 1f) {
            Fixed(it, 3, 10f)
        }
        assertEquals("abcdef", joined(pages))
        assertTrue(pages.size >= 2)
    }

    @Test fun noParagraphsIsOneEmptyPage() {
        val pages = plan(emptyList())
        assertEquals(1, pages.size)
        assertTrue(pages.single().isEmpty())
    }

    @Test fun blankParagraphsAreSkipped() {
        val pages = plan(listOf("", "hello"))
        assertEquals("hello", joined(pages))
    }

    @Test fun trailingNewlinesAreNotCarriedIntoASlice() {
        val pages = plan(listOf("hello\n"), width = 100)
        assertEquals("hello", pages.single().single().text)
    }
}
