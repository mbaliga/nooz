package xyz.mdhv.riverwip.feature.reader

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.width
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.height
import androidx.compose.ui.unit.width
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import xyz.mdhv.riverwip.design.R as DesignR
import xyz.mdhv.riverwip.design.RiverTheme
import xyz.mdhv.riverwip.model.StandEmpty

/** The Stand's own controls, laid out and pressed rather than reasoned about. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], qualifiers = "w1000dp-h800dp")
class StandTest {

    @get:Rule
    val compose = createComposeRule()

    private val context = ApplicationProvider.getApplicationContext<android.app.Application>()
    private fun string(id: Int, vararg args: Any) = context.getString(id, *args)

    private val buttons = listOf(
        DesignR.string.list_filter_region_topic,
        DesignR.string.list_sort_newest,
        DesignR.string.list_mix_off,
        DesignR.string.list_showing_all,
        DesignR.string.list_open_clippings,
        DesignR.string.list_fetch_now,
        DesignR.string.list_settings,
    )

    private fun controls(width: Dp, pressed: MutableList<String> = mutableListOf()) {
        compose.setContent {
            RiverTheme {
                Box(Modifier.width(width)) {
                    StandControls(
                        summary = "Europe & Africa | Politics & Power +3",
                        filterActive = true,
                        groupedBySource = false,
                        diversified = false,
                        showUnreadOnly = false,
                        isRefreshing = false,
                        canRefresh = true,
                        onOpenEdit = { pressed += "edit" },
                        onOpenFilter = { pressed += "filter" },
                        onToggleGrouped = { pressed += "sort" },
                        onToggleDiversified = { pressed += "mix" },
                        onToggleUnreadOnly = { pressed += "unread" },
                        onOpenClippings = { pressed += "clippings" },
                        onRefresh = { pressed += "refresh" },
                        onOpenSettings = { pressed += "settings" },
                    )
                }
            }
        }
    }

    private fun assertEveryButtonFits(width: Dp) {
        controls(width)
        for (id in buttons) {
            val name = string(id)
            val bounds = compose.onNode(hasContentDescription(name) and hasClickAction()).getUnclippedBoundsInRoot()
            assertTrue("“$name” is ${bounds.width} x ${bounds.height} on a $width Stand", bounds.width >= 40.dp && bounds.height >= 40.dp)
            assertTrue("“$name” ends at ${bounds.right}, past a $width Stand", bounds.right <= width + 1.dp && bounds.left >= (-1).dp)
        }
    }

    // A phone's Stand is the screen less the 64dp peek of the resting article and
    // 32dp of margin: 264dp on a 360dp phone, 316dp on a 412dp one.
    @Test fun everyButtonIsThereOnASmallPhone() = assertEveryButtonFits(264.dp)
    @Test fun everyButtonIsThereOnALargePhone() = assertEveryButtonFits(316.dp)
    @Test fun everyButtonIsThereOnATablet() = assertEveryButtonFits(700.dp)

    @Test fun eachButtonDoesItsOwnThing() {
        val pressed = mutableListOf<String>()
        controls(316.dp, pressed)
        for (id in buttons) compose.onNode(hasContentDescription(string(id)) and hasClickAction()).performClick()
        assertEquals(listOf("filter", "sort", "mix", "unread", "clippings", "refresh", "settings"), pressed)
    }

    @Test fun anEmptyStandSaysWhatWouldHelpAndTheWordsCanBeTapped() {
        var tapped = 0
        compose.setContent { RiverTheme { EmptyStand(StandEmpty.FILTERED, sourceCount = 5) { tapped++ } } }
        compose.onNodeWithText(string(DesignR.string.empty_filtered)).assertHasClickAction().performClick()
        assertEquals(1, tapped)
    }

    @Test fun anEmptyStandNamesHowManySourcesItAsked() {
        compose.setContent { RiverTheme { EmptyStand(StandEmpty.UNREACHABLE, sourceCount = 1) {} } }
        compose.onNodeWithText(string(DesignR.string.empty_unreachable, string(DesignR.string.loom_source_one, 1))).assertExists()
    }
}
