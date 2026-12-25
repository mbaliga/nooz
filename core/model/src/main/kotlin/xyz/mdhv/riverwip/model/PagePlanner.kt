package xyz.mdhv.riverwip.model

/**
 * Splits an article's paragraphs into screens, the way a book does: each page
 * is filled with whole lines, a paragraph that does not fit carries on at the
 * top of the next page, and a line is never cut in half.
 *
 * Pure. It never measures text itself; the caller says how tall each line is
 * (in the app, from Compose's text measurer), so the page breaks are exactly the
 * lines that were laid out, and so can be tested without a screen.
 */
object PagePlanner {

    /** The lines one paragraph wraps to at the page's width, as the caller measured them. */
    interface Lines {
        val count: Int
        fun top(line: Int): Float
        fun bottom(line: Int): Float
        /** Character offset where [line] starts in the paragraph. */
        fun start(line: Int): Int
        /** Character offset just past the end of [line]. */
        fun end(line: Int): Int
    }

    /**
     * A run of a paragraph's text that sits on one page. [endsParagraph] is true
     * for the run that finishes its paragraph, which is where the gap before the
     * next paragraph goes.
     */
    data class Slice(val text: String, val endsParagraph: Boolean)

    /**
     * Pages of [Slice]s. The first page shares its room with the headline block,
     * so it has its own capacity ([firstCapacity]); when that is less than
     * [minFirstBody], the first page is left to the headline alone and the body
     * starts on page 2. A single line taller than a page is still placed, on a
     * page of its own, rather than looping forever. Never empty: there is always
     * a first page, which may hold no body text.
     *
     * [gap] is the room between paragraphs, in the same units as the lines.
     */
    fun plan(
        paragraphs: List<String>,
        firstCapacity: Float,
        capacity: Float,
        gap: Float,
        minFirstBody: Float,
        measure: (String) -> Lines,
    ): List<List<Slice>> {
        val pages = ArrayList<MutableList<Slice>>()
        var current = ArrayList<Slice>()
        pages.add(current)
        var room = if (firstCapacity >= minFirstBody) firstCapacity else 0f
        var used = 0f

        fun newPage() {
            current = ArrayList()
            pages.add(current)
            room = capacity
            used = 0f
        }

        for (paragraph in paragraphs) {
            val lines = measure(paragraph)
            if (lines.count == 0) continue
            var line = 0
            while (line < lines.count) {
                val top = lines.top(line)
                var end = line
                while (end < lines.count && lines.bottom(end) - top <= room - used) end++
                if (end == line) {
                    // Nothing fits. A page that already holds text, or the
                    // headline page, gives way to a fresh one; a fresh page
                    // takes one line whatever its height, so it always advances.
                    if (current.isNotEmpty() || pages.size == 1) {
                        newPage()
                        continue
                    }
                    end = line + 1
                }
                val text = paragraph.substring(lines.start(line), lines.end(end - 1)).trimEnd()
                val finishes = end == lines.count
                if (text.isNotEmpty()) current.add(Slice(text, endsParagraph = finishes))
                used += lines.bottom(end - 1) - top
                line = end
                if (!finishes) newPage()
            }
            used += gap
        }
        return pages
    }
}
