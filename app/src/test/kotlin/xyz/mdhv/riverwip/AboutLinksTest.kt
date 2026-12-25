package xyz.mdhv.riverwip

import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/** About has to name the maker, the site and the policy that Google Play was given, or the two drift apart. */
class AboutLinksTest {
    private val declared = File("../docs/store/play-console.md").readText()

    @Test fun aboutLinksThePolicyAndSiteDeclaredToPlay() {
        assertTrue(declared.contains("| Privacy policy | `$PRIVACY_POLICY` |"))
        assertTrue(declared.contains("site: `$PUBLISHER_SITE`"))
    }

    @Test fun aboutNamesTheDeclaredPublisherInEveryLanguageItIsWrittenIn() {
        assertTrue(declared.contains("**Publisher name:** `A System of Cells`"))
        val bodies = File("../i18n/strings").listFiles().orEmpty().flatMap { file ->
            file.readLines().filter { "\"settings_about_body\"" in it }
        }
        assertTrue(bodies.isNotEmpty())
        for (body in bodies) assertTrue(body, "A System of Cells" in body)
    }
}
