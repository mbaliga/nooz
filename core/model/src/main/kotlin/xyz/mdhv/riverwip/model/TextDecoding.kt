package xyz.mdhv.riverwip.model

import java.nio.ByteBuffer
import java.nio.CharBuffer
import java.nio.charset.Charset
import java.nio.charset.CodingErrorAction

/**
 * Turns a fetched page or feed into text in the encoding it was written in.
 *
 * In order: a byte order mark; the charset the server named; the one the
 * document names for itself (an XML declaration or an HTML `<meta>`); then
 * UTF-8, or Windows-1252 when the bytes are not UTF-8 at all, which is what
 * browsers assume too.
 *
 * One exception. Servers often name an old default for pages that are really
 * UTF-8. Text that holds accented or non-Latin letters and is valid UTF-8
 * throughout is UTF-8, whatever the label says.
 */
object TextDecoding {
    private const val HEAD_BYTES = 4096
    private val WINDOWS_1252: Charset = Charset.forName("windows-1252")
    private val HEADER_CHARSET = Regex("charset\\s*=\\s*[\"']?\\s*([A-Za-z0-9._:-]+)", RegexOption.IGNORE_CASE)
    private val XML_ENCODING = Regex("<\\?xml[^>]*?encoding\\s*=\\s*[\"']([A-Za-z0-9._:-]+)[\"']", RegexOption.IGNORE_CASE)
    private val META_CHARSET = Regex("<meta[^>]*?charset\\s*=\\s*[\"']?\\s*([A-Za-z0-9._:-]+)", RegexOption.IGNORE_CASE)

    fun decode(bytes: ByteArray, contentType: String?): String {
        byteOrderMark(bytes)?.let { (charset, length) -> return String(bytes, length, bytes.size - length, charset) }
        val named = contentType?.let { HEADER_CHARSET.find(it) }?.let { charsetFor(it.groupValues[1]) }
            ?: namedInside(bytes)
        if (named != null && isUtf16(named)) return String(bytes, named)
        val nonAscii = bytes.any { it < 0 }
        return when {
            nonAscii && isUtf8(bytes) -> String(bytes, Charsets.UTF_8)
            named != null -> String(bytes, named)
            nonAscii -> String(bytes, WINDOWS_1252)
            else -> String(bytes, Charsets.UTF_8)
        }
    }

    private fun byteOrderMark(b: ByteArray): Pair<Charset, Int>? {
        fun at(i: Int) = if (i < b.size) b[i].toInt() and 0xFF else -1
        return when {
            at(0) == 0xEF && at(1) == 0xBB && at(2) == 0xBF -> Charsets.UTF_8 to 3
            at(0) == 0xFF && at(1) == 0xFE -> Charsets.UTF_16LE to 2
            at(0) == 0xFE && at(1) == 0xFF -> Charsets.UTF_16BE to 2
            else -> null
        }
    }

    /** The document's own label. It was readable as ASCII, so a label that claims UTF-16 is wrong and is ignored. */
    private fun namedInside(bytes: ByteArray): Charset? {
        val head = String(bytes, 0, minOf(bytes.size, HEAD_BYTES), Charsets.ISO_8859_1)
        val label = (XML_ENCODING.find(head) ?: META_CHARSET.find(head))?.groupValues?.get(1) ?: return null
        return charsetFor(label)?.takeUnless { isUtf16(it) }
    }

    private fun isUtf16(charset: Charset): Boolean = charset.name().startsWith("UTF-16")

    /**
     * The charset a label means in practice. Pages labelled with the narrower
     * standard are written with the wider one that grew out of it, so the wider
     * one is tried first. Null when this device knows neither.
     */
    private fun charsetFor(label: String): Charset? {
        val wider = when (label.lowercase()) {
            "iso-8859-1", "iso8859-1", "latin1", "us-ascii", "ascii" -> "windows-1252"
            "iso-8859-9", "latin5" -> "windows-1254"
            "gb2312", "gbk", "x-gbk" -> "GB18030"
            "shift_jis", "shift-jis", "sjis", "x-sjis" -> "windows-31j"
            "utf-16" -> "UTF-16LE"
            else -> label
        }
        return known(wider) ?: known(label)
    }

    private fun known(name: String): Charset? = try {
        Charset.forName(name)
    } catch (_: IllegalArgumentException) {
        null
    }

    /** Valid UTF-8 all the way. A body cut short in the middle of a letter still counts. */
    private fun isUtf8(bytes: ByteArray): Boolean {
        val decoder = Charsets.UTF_8.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT)
        val input = ByteBuffer.wrap(bytes)
        val scratch = CharBuffer.allocate(HEAD_BYTES)
        while (true) {
            val result = decoder.decode(input, scratch, false)
            if (result.isError) return false
            if (result.isUnderflow) return true
            scratch.clear()
        }
    }
}
