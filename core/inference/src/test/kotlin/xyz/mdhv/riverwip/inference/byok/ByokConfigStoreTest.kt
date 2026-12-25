package xyz.mdhv.riverwip.inference.byok

import android.content.SharedPreferences
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey

class ByokConfigStoreTest {
    private val prefs = MemoryPreferences()
    private val phoneKey: SecretKey = newKey()
    private val sealer = KeystoreSealer { phoneKey }
    private val config = ByokConfig("https://api.example.com/v1", "sk-very-secret", "some-model")

    @Test fun whatIsSavedComesBack() {
        ByokConfigStore(prefs, sealer).save(config)
        assertEquals(config, ByokConfigStore(prefs, sealer).load())
    }

    @Test fun theKeyIsNotReadableInTheFile() {
        ByokConfigStore(prefs, sealer).save(config)
        assertTrue(prefs.all.values.none { "very-secret" in it.toString() })
    }

    @Test fun aKeySavedByAnEarlierVersionStillWorksAndIsSealedOnFirstUse() {
        prefs.edit().putString("base_url", config.baseUrl).putString("api_key", config.apiKey).putString("model", config.model).apply()

        assertEquals(config, ByokConfigStore(prefs, sealer).load())
        assertFalse("the readable copy is gone", prefs.contains("api_key"))
        assertEquals("and it still works afterwards", config, ByokConfigStore(prefs, sealer).load())
    }

    @Test fun aKeySealedOnAnotherPhoneReadsAsNoKeyRatherThanAsGarbage() {
        ByokConfigStore(prefs, sealer).save(config)
        val otherPhone = ByokConfigStore(prefs, KeystoreSealer { newKeyOnce })
        assertEquals("", otherPhone.load().apiKey)
        assertFalse(otherPhone.isConfigured)
    }

    @Test fun aPhoneWhoseKeystoreFailsStillKeepsTheKey() {
        val broken = object : KeySealer {
            override fun seal(plain: String): String = error("keystore unavailable")
            override fun open(sealed: String): String? = null
        }
        ByokConfigStore(prefs, broken).save(config)
        assertEquals(config, ByokConfigStore(prefs, broken).load())
    }

    @Test fun removingTheKeyRemovesEveryFormOfIt() {
        val store = ByokConfigStore(prefs, sealer)
        store.save(config)
        store.clear()
        assertTrue(prefs.all.isEmpty())
        assertFalse(store.isConfigured)
    }

    @Test fun sealingTwiceNeverRepeatsAndDamageIsNoticed() {
        val a = sealer.seal("x")
        assertNotEquals(a, sealer.seal("x"))
        assertNull(sealer.open("not sealed at all"))
        assertNull(sealer.open(a.dropLast(4) + "AAAA"))
    }

    private val newKeyOnce = newKey()

    private fun newKey(): SecretKey = KeyGenerator.getInstance("AES").apply { init(256) }.generateKey()
}

/** Just enough of [SharedPreferences] to stand in for a file. */
private class MemoryPreferences : SharedPreferences {
    private val map = LinkedHashMap<String, Any?>()

    override fun getAll(): MutableMap<String, *> = map
    override fun getString(key: String, defValue: String?): String? = map[key] as String? ?: defValue
    override fun getStringSet(key: String, defValues: MutableSet<String>?): MutableSet<String>? = defValues
    override fun getInt(key: String, defValue: Int): Int = defValue
    override fun getLong(key: String, defValue: Long): Long = defValue
    override fun getFloat(key: String, defValue: Float): Float = defValue
    override fun getBoolean(key: String, defValue: Boolean): Boolean = defValue
    override fun contains(key: String): Boolean = key in map
    override fun registerOnSharedPreferenceChangeListener(l: SharedPreferences.OnSharedPreferenceChangeListener?) = Unit
    override fun unregisterOnSharedPreferenceChangeListener(l: SharedPreferences.OnSharedPreferenceChangeListener?) = Unit

    override fun edit(): SharedPreferences.Editor = object : SharedPreferences.Editor {
        private val writes = ArrayList<() -> Unit>()
        override fun putString(key: String, value: String?) = apply { writes += { map[key] = value } }
        override fun remove(key: String) = apply { writes += { map.remove(key); Unit } }
        override fun clear() = apply { writes += { map.clear() } }
        override fun putStringSet(key: String, values: MutableSet<String>?) = this
        override fun putInt(key: String, value: Int) = this
        override fun putLong(key: String, value: Long) = this
        override fun putFloat(key: String, value: Float) = this
        override fun putBoolean(key: String, value: Boolean) = this
        override fun commit(): Boolean { apply(); return true }
        override fun apply() { writes.forEach { it() }; writes.clear() }
    }
}
