package xyz.mdhv.riverwip.design

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.Toast

/**
 * Hand a web address to whatever the reader uses for them, and say so when
 * nothing can take it.
 *
 * A link in Nooz comes from someone else's feed, and a phone can have no
 * browser enabled (work profiles, parental controls), so both halves of
 * `startActivity(ACTION_VIEW)` can fail, and it fails by throwing: tapping
 * "Read the full story" took the app down. Only http and https go out, so a feed
 * cannot use a story's link to start some other app.
 */
fun Context.openLink(url: String?) {
    val opened = isWebAddress(url) && runCatching {
        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }.isSuccess
    if (!opened) Toast.makeText(this, R.string.link_cannot_open, Toast.LENGTH_LONG).show()
}

/** True for an absolute http or https address with a host. */
fun isWebAddress(url: String?): Boolean {
    val rest = url?.trim()?.let { WEB_SCHEME.matchAt(it, 0)?.let { m -> it.substring(m.value.length) } } ?: return false
    return rest.isNotEmpty() && rest.first() !in "/?#"
}

private val WEB_SCHEME = Regex("https?://", RegexOption.IGNORE_CASE)
