package xyz.mdhv.riverwip.model

import org.junit.Assert.assertEquals
import org.junit.Test
import java.nio.charset.Charset

class TextDecodingTest {
    private fun bytes(text: String, charset: String) = text.toByteArray(Charset.forName(charset))

    @Test fun theServersLabelIsHonoured() {
        val text = "<p>Привет, мир</p>"
        assertEquals(text, TextDecoding.decode(bytes(text, "windows-1251"), "text/html; charset=windows-1251"))
        assertEquals(text, TextDecoding.decode(bytes(text, "KOI8-R"), "text/html;charset=\"koi8-r\""))
    }

    @Test fun theDocumentsOwnLabelIsHonoured() {
        val xml = "<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?><rss><title>Le café déçu</title></rss>"
        assertEquals(xml, TextDecoding.decode(bytes(xml, "ISO-8859-1"), "application/rss+xml"))
        val html = "<html><head><meta charset=Shift_JIS><title>日本語の新聞</title></head></html>"
        assertEquals(html, TextDecoding.decode(bytes(html, "Shift_JIS"), "text/html"))
        val older = "<html><head><meta http-equiv=\"Content-Type\" content=\"text/html; charset=euc-kr\">한국어</head></html>"
        assertEquals(older, TextDecoding.decode(bytes(older, "EUC-KR"), null))
    }

    @Test fun curlyQuotesUnderALatin1LabelAreReadable() {
        val text = "“Quoted” – it’s €5"
        assertEquals(text, TextDecoding.decode(bytes(text, "windows-1252"), "text/html; charset=ISO-8859-1"))
    }

    @Test fun utf8UnderTheWrongLabelStaysUtf8() {
        val text = "<p>ఆంధ్ర ప్రదేశ్ and café</p>"
        assertEquals(text, TextDecoding.decode(bytes(text, "UTF-8"), "text/xml; charset=ISO-8859-1"))
    }

    @Test fun unlabelledPagesAreUtf8OrElseWindows1252() {
        assertEquals("मोदी", TextDecoding.decode(bytes("मोदी", "UTF-8"), "text/html"))
        assertEquals("naïve", TextDecoding.decode(bytes("naïve", "windows-1252"), null))
        assertEquals("plain", TextDecoding.decode(bytes("plain", "US-ASCII"), "text/html; charset=no-such-charset"))
        assertEquals("", TextDecoding.decode(ByteArray(0), null))
    }

    @Test fun byteOrderMarksDecideAndAreDropped() {
        val le = byteArrayOf(0xFF.toByte(), 0xFE.toByte()) + "héllo".toByteArray(Charsets.UTF_16LE)
        assertEquals("héllo", TextDecoding.decode(le, "text/xml; charset=utf-8"))
        val utf8 = byteArrayOf(0xEF.toByte(), 0xBB.toByte(), 0xBF.toByte()) + "héllo".toByteArray()
        assertEquals("héllo", TextDecoding.decode(utf8, null))
    }

    @Test fun aBodyCutShortInsideALetterIsStillUtf8() {
        val whole = "naïve café ".repeat(1_000).toByteArray() + "é".toByteArray()
        val cut = whole.copyOf(whole.size - 1)
        assertEquals("naïve café naïve", TextDecoding.decode(cut, "text/html; charset=iso-8859-1").take(16))
    }
}
