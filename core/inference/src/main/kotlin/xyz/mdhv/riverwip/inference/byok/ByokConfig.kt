package xyz.mdhv.riverwip.inference.byok

import android.content.Context
import android.content.SharedPreferences

/**
 * Bring-your-own-key config (owner's #18): the user's own OpenAI-compatible
 * endpoint, key, and model. This routes a rewrite to *their* provider, on their
 * terms — always cloud-marked ([xyz.mdhv.riverwip.inference.Provenance.CLOUD]),
 * never on by default, and never included in the data export.
 */
data class ByokConfig(
    val baseUrl: String = "",
    val apiKey: String = "",
    val model: String = "",
) {
    val isComplete: Boolean get() = baseUrl.isNotBlank() && apiKey.isNotBlank() && model.isNotBlank()

    /** The chat-completions endpoint for this base URL (OpenAI-compatible). */
    val chatCompletionsUrl: String
        get() {
            val trimmed = baseUrl.trim().trimEnd('/')
            return if (trimmed.endsWith("/chat/completions")) trimmed else "$trimmed/chat/completions"
        }
}

/**
 * Stores the BYOK config in private preferences. The key itself is sealed by
 * [KeySealer] (Android Keystore), is excluded from the data export, and is left
 * out of backups and device transfers (`data_extraction_rules.xml`).
 *
 * A key saved by an earlier version is stored as it was typed; the first [load]
 * seals it. On a phone whose Keystore refuses to work the key is kept unsealed,
 * as before, in the app's private storage: the reader asked for it to be saved,
 * and it is no worse off than it was.
 */
class ByokConfigStore(
    private val prefs: SharedPreferences,
    private val sealer: KeySealer = KeystoreSealer(),
) {
    constructor(context: Context) :
        this(context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE))

    fun load(): ByokConfig = ByokConfig(
        baseUrl = prefs.getString(KEY_URL, "").orEmpty(),
        apiKey = loadKey(),
        model = prefs.getString(KEY_MODEL, "").orEmpty(),
    )

    fun save(config: ByokConfig) {
        val edit = prefs.edit()
            .putString(KEY_URL, config.baseUrl.trim())
            .putString(KEY_MODEL, config.model.trim())
        putKey(edit, config.apiKey.trim())
        edit.apply()
    }

    fun clear() = prefs.edit().clear().apply()

    /** True when there's enough to attempt a call (checked by the provider's isAvailable). */
    val isConfigured: Boolean get() = load().isComplete

    private fun loadKey(): String {
        prefs.getString(KEY_SEALED, null)?.let { return sealer.open(it).orEmpty() }
        val unsealed = prefs.getString(KEY_PLAIN, "").orEmpty()
        if (unsealed.isNotEmpty()) prefs.edit().also { putKey(it, unsealed) }.apply()
        return unsealed
    }

    private fun putKey(edit: SharedPreferences.Editor, key: String) {
        val sealed = if (key.isEmpty()) null else runCatching { sealer.seal(key) }.getOrNull()
        if (sealed != null) {
            edit.putString(KEY_SEALED, sealed).remove(KEY_PLAIN)
        } else {
            edit.putString(KEY_PLAIN, key).remove(KEY_SEALED)
        }
    }

    companion object {
        private const val PREFS = "byok_config"
        private const val KEY_URL = "base_url"
        private const val KEY_PLAIN = "api_key"
        private const val KEY_SEALED = "api_key_sealed"
        private const val KEY_MODEL = "model"
    }
}
