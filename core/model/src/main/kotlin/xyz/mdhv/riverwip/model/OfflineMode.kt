package xyz.mdhv.riverwip.model

import java.io.IOException

/**
 * Process-wide offline switch (the reader's "Offline" toggle). While on, no
 * request of any kind leaves the device: every place that opens a connection
 * calls [check] first and refuses with [OfflineException], the background fetch
 * worker does nothing, and image loading is served from cache only. Everything
 * already on the device — the stored items, cached full text, cached images —
 * keeps working.
 *
 * Kept as a tiny global rather than threaded through every repository because
 * connections are opened in several modules and the whole point is that no path
 * can forget to honour it. That includes the ones that are not feeds: a
 * dictionary, translation or model download, and a rewrite sent to the reader's
 * own provider. `OfflineModeCoverageTest` fails on a new `openConnection` that
 * skips the check. It lives in `:core:model` because `:core:data` and
 * `:core:inference` both open connections and neither depends on the other. It
 * is driven from the persisted setting by the Application at startup.
 */
object OfflineMode {
    @Volatile
    var enabled: Boolean = false

    /** Call before opening any connection. */
    fun check() {
        if (enabled) throw OfflineException()
    }
}

/** Thrown instead of touching the network while [OfflineMode] is on. */
class OfflineException : IOException("Offline mode is on")
