package xyz.mdhv.riverwip.model

import org.junit.Assert.assertEquals
import org.junit.Test

class WebAddressTest {
    @Test fun ordinaryAddressesBecomeSecureOnes() {
        val expected = mapOf(
            "bbc.com" to "https://bbc.com",
            "  www.example.org/feed?x=1 " to "https://www.example.org/feed?x=1",
            "example.org/go?to=http://other.example" to "https://example.org/go?to=http://other.example",
            "http://feeds.example.org/rss" to "https://feeds.example.org/rss",
            "HTTP://example.org:80/rss" to "https://example.org/rss",
            "http://example.org:8080/rss" to "https://example.org:8080/rss",
            "feed://example.org/rss" to "https://example.org/rss",
            "feed:https://example.org/rss" to "https://example.org/rss",
            "//example.org/rss" to "https://example.org/rss",
            "feeds.example.org/rss" to "https://feeds.example.org/rss",
        )
        for ((typed, fetched) in expected) assertEquals(typed, fetched, WebAddress.toHttps(typed))
    }

    @Test fun addressesThatAreAlreadyCompleteAreLeftAlone() {
        for (a in listOf("https://example.org/rss", "HTTPS://example.org", "ftp://example.org/x", "")) {
            assertEquals(a, WebAddress.toHttps(a))
        }
    }
}
