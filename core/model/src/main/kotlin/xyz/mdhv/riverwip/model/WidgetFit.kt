package xyz.mdhv.riverwip.model

import kotlin.math.ceil

/**
 * How many lines a text takes, estimated without a phone: an average letter is
 * about half its text size wide (a little more in the serif the rows and the
 * summary are set in, 14sp and up), a CJK one the full size, and words wrap
 * whole. Widgets use it to choose between two ways of saying a thing, or
 * two orders of what to leave out, never to cut: if the estimate is short, the
 * TextView's own line limit and ellipsis still hold.
 */
object TextFit {
    private const val LETTER = 0.5f
    private const val LETTER_SERIF = 0.54f
    private const val WIDE_LETTER = 0.85f
    private const val CAPITAL = 0.65f
    private const val THIN = 0.28f
    private const val SPACE = 0.26f

    private fun width(c: Char, sizeSp: Float): Float = when {
        c == ' ' -> SPACE
        c.code in 0x2E80..0xD7FF || c.code in 0xF900..0xFFEF -> 1f
        c in "mwMW" -> WIDE_LETTER
        c in "ijltf.,:;'/·|" -> THIN
        c.isUpperCase() -> CAPITAL
        sizeSp >= 14f -> LETTER_SERIF
        else -> LETTER
    }

    private fun breaksAfterEveryLetter(c: Char): Boolean = c.code in 0x2E80..0xD7FF

    fun lines(text: CharSequence, sizeSp: Float, widthDp: Float, fontScale: Float = 1f): Int {
        val room = widthDp / (sizeSp * fontScale)
        var lines = 1
        var used = 0f
        for (word in text.trim().split(' ', '\n')) {
            val long = word.sumOf { width(it, sizeSp).toDouble() }.toFloat()
            val gap = if (used == 0f) 0f else SPACE
            when {
                used + gap + long <= room -> used += gap + long
                word.any(::breaksAfterEveryLetter) -> {
                    val all = used + gap + long
                    lines += ceil(all / room).toInt() - 1
                    used = all % room
                }
                else -> {
                    if (used > 0f) lines++
                    lines += ceil(long / room).toInt() - 1
                    used = if (long <= room) long else long % room
                }
            }
        }
        return lines
    }

    /** False when a word is wider than the line, so it would be broken in the middle. */
    fun wordsFit(text: CharSequence, sizeSp: Float, widthDp: Float, fontScale: Float = 1f): Boolean =
        text.trim().split(' ', '\n').all { word ->
            word.any(::breaksAfterEveryLetter) || word.sumOf { width(it, sizeSp).toDouble() } <= widthDp / (sizeSp * fontScale)
        }
}

/** What the one-line summary draws at one size: the lines its name gets (0 hides it) and the text under it. */
data class SummaryFit(val nameLines: Int, val textLines: Int, val words: Words) {
    enum class Words { FULL, TERSE }
}

/** What the summary may say. */
data class SummaryText(
    val name: CharSequence,
    val full: CharSequence,
    /** [full] in a few words, for a place too small for it; read under the widget's name. */
    val terse: CharSequence? = null,
    /** A few words that make sense without the name; null when nothing short does. */
    val alone: CharSequence? = null,
    /** [full] makes sense without the name. */
    val standsAlone: Boolean = false,
    /** [full] is a headline: it may end in "…", so it never gives way to the name. */
    val open: Boolean = false,
)

/** How a small layout is set two cells wide, and the height that needs. A slot with 0 lines is left out. */
data class NarrowFit(
    val heightDp: Float,
    val name: Int,
    val aside: Int = 0,
    val rowTitle: Int = 0,
    val rowMeta: Int = 0,
    val caption: Int = 0,
    val footer: Int = 0,
)

/**
 * The two places where a widget's words outgrow it: the one-line summary, and
 * two cells of width. A date, a count or the widget's name cut off with "…"
 * says something false or nothing, so these give up whole parts instead, the
 * least needed first; TalkBack still says all of them.
 */
object WidgetFit {
    /** What two cells leave for text on a common phone: 130dp less the launcher's own margin and the padding. */
    const val NARROW_TEXT = 92f
    /** The same at four cells, 250dp being the least the wide layouts take. */
    const val WIDE_TEXT = 220f

    private const val SMALL = 12f
    private const val BODY = 14f

    /** The heights the summary is offered at. The first is drawn at any height below the second too. */
    fun summaryHeights(wide: Boolean, fontScale: Float): List<Float> {
        val row = WidgetSizing.TINY_PADDING + (WidgetSizing.LINE_SMALL + WidgetSizing.LINE_BODY) * fontScale
        return (listOf(WidgetSizing.TINY_DP, row, 102f, 140f) + if (wide) emptyList() else listOf(210f)).distinct().sorted()
    }

    fun summary(text: SummaryText, wide: Boolean, heightDp: Float, fontScale: Float): SummaryFit {
        val width = if (wide) WIDE_TEXT else NARROW_TEXT
        val room = (heightDp - WidgetSizing.TINY_PADDING) / fontScale
        val nameLines = TextFit.lines(text.name, SMALL, width, fontScale)
        fun linesLeft(name: Int) = ((room - name * WidgetSizing.LINE_SMALL + 0.01f) / WidgetSizing.LINE_BODY).toInt()
        fun fits(words: CharSequence, name: Int) =
            TextFit.lines(words, BODY, width, fontScale) <= linesLeft(name) && TextFit.wordsFit(words, BODY, width, fontScale)
        if (text.open) {
            val named = linesLeft(nameLines)
            return if (named >= (if (wide) 1 else 2)) SummaryFit(nameLines, named, SummaryFit.Words.FULL)
            else SummaryFit(0, linesLeft(0).coerceAtLeast(1), SummaryFit.Words.FULL)
        }
        if (fits(text.full, nameLines)) return SummaryFit(nameLines, linesLeft(nameLines), SummaryFit.Words.FULL)
        if (text.standsAlone && fits(text.full, 0)) return SummaryFit(0, linesLeft(0), SummaryFit.Words.FULL)
        if (text.terse != null && fits(text.terse, nameLines)) return SummaryFit(nameLines, linesLeft(nameLines), SummaryFit.Words.TERSE)
        // From here the name goes: only words that make sense without it are left.
        return SummaryFit(0, linesLeft(0).coerceAtLeast(1), if (text.alone != null) SummaryFit.Words.TERSE else SummaryFit.Words.FULL)
    }

    private fun small(lines: Int) = lines * WidgetSizing.LINE_SMALL
    private fun body(lines: Int) = lines * WidgetSizing.LINE_BODY
    private fun nameLines(name: CharSequence, scale: Float) = TextFit.lines(name, SMALL, NARROW_TEXT, scale).coerceAtMost(3)
    private fun smallLines(text: CharSequence?, scale: Float, most: Int) =
        if (text.isNullOrBlank()) 0 else TextFit.lines(text, SMALL, NARROW_TEXT, scale).coerceAtMost(most)

    /**
     * One list row two cells wide. The name and the footer (the end mark, the
     * credit) are whole at every height; the row's title grows with the room,
     * then its source and the header's note join.
     */
    fun narrowRow(
        name: CharSequence, aside: CharSequence?, asideNeeded: Boolean, footer: CharSequence?, hasMeta: Boolean,
        titleLines: List<Int>, fontScale: Float,
    ): List<NarrowFit> {
        val names = nameLines(name, fontScale)
        val foot = smallLines(footer, fontScale, 3)
        return titleLines.mapIndexed { i, title ->
            val note = if (aside.isNullOrBlank() || (i == 0 && !asideNeeded)) 0 else smallLines(aside, fontScale, 2)
            val meta = if (hasMeta && i > 0) 1 else 0
            val row = maxOf(WidgetSizing.ROW_MIN, WidgetSizing.ROW_PADDING + (body(title) + small(meta)) * fontScale)
            val height = WidgetSizing.PADDING + row + WidgetSizing.LIST_FOOTER_GAP + small(names + note + foot) * fontScale
            NarrowFit(height, names, note, title, meta, footer = foot)
        }
    }

    /** Source health two cells wide: every state's count whole, or the plain sentence when nothing is wrong. */
    fun narrowHealth(name: CharSequence, title: CharSequence, counts: CharSequence?, footer: CharSequence, fontScale: Float): List<NarrowFit> {
        val names = nameLines(name, fontScale)
        val lines = TextFit.lines(title, BODY, NARROW_TEXT, fontScale)
        val meta = smallLines(counts, fontScale, 10)
        val foot = smallLines(footer, fontScale, 2)
        val height = WidgetSizing.PADDING + WidgetSizing.ROW_PADDING + WidgetSizing.LIST_FOOTER_GAP + (body(lines) + small(names + meta + foot)) * fontScale
        return listOf(NarrowFit(height, names, rowTitle = lines, rowMeta = meta, footer = foot))
    }

    /** The small number and the small picture two cells wide: the counts whole, then "as of" where it fits whole. */
    fun narrowFigure(template: WidgetTemplate, name: CharSequence, aside: CharSequence?, caption: CharSequence?, footer: CharSequence?, fontScale: Float): List<NarrowFit> {
        val names = nameLines(name, fontScale)
        val note = smallLines(aside, fontScale, 2)
        val words = smallLines(caption, fontScale, 4)
        val foot = smallLines(footer, fontScale, 2)
        val figure = if (template == WidgetTemplate.IMAGE) WidgetSizing.PICTURE_GAP + WidgetSizing.PICTURE_SMALL
        else WidgetSizing.GAP + (WidgetSizing.LINE_VALUE_SMALL + small(2)) * fontScale
        val base = WidgetSizing.PADDING + figure + WidgetSizing.GAP + small(names + note + words) * fontScale
        val short = NarrowFit(base, names, note, caption = words)
        return if (foot == 0) listOf(short) else listOf(short, short.copy(heightDp = base + WidgetSizing.GAP + small(foot) * fontScale, footer = foot))
    }
}
