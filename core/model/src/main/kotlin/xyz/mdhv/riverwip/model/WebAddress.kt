package xyz.mdhv.riverwip.model

/**
 * What a person types, or an older OPML file holds, turned into an address Nooz
 * can fetch. Android refuses plain `http` for apps, so every address is fetched
 * over `https`: a bare `example.com`, an `http://` one and a `feed://` one all
 * become the secure form of themselves. Anything else passes through as it is.
 */
object WebAddress {
    private val SCHEME = Regex("^[A-Za-z][A-Za-z0-9+.-]*://")
    private val PLAIN_HTTP_PORT = Regex("^([^/?#]*):80(?=[/?#]|$)")

    fun toHttps(raw: String): String {
        var address = raw.trim()
        if (address.startsWith("feed:", ignoreCase = true)) {
            // Both spellings exist: feed://example.com/rss and feed:https://example.com/rss.
            address = address.substring("feed:".length).removePrefix("//")
        }
        return when {
            address.isEmpty() -> address
            address.startsWith("http://", ignoreCase = true) ->
                "https://" + address.substring("http://".length).replace(PLAIN_HTTP_PORT, "$1")
            address.startsWith("//") -> "https:$address"
            SCHEME.containsMatchIn(address) -> address
            else -> "https://$address"
        }
    }
}
