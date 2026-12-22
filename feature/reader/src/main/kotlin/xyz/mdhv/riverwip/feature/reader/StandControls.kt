package xyz.mdhv.riverwip.feature.reader

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Sort
import androidx.compose.material.icons.filled.Bookmarks
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Shuffle
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import xyz.mdhv.riverwip.design.R as DesignR
import xyz.mdhv.riverwip.design.Tokens

/**
 * Seven 48dp buttons and the filter summary need about this much. Narrower than
 * this, the buttons that shape the list take a line of their own.
 */
private val ONE_LINE_MIN_WIDTH = 520.dp

/**
 * The Stand's control line: the region | topics summary (tap for Sources), a
 * quiet refresh, and the settings cog where the owner asked for it, beside the
 * summary; then what shapes the list (filter, sort, mix, unread) and Clippings.
 *
 * All seven buttons used to share one row with the summary. Seven touch targets
 * are 336dp before a word of text, and on a phone the Stand is narrower than the
 * screen, because the resting article peeks at its edge. A Compose row hands
 * whatever is left to each child in turn, so the last ones, Refresh and the
 * settings cog, were laid out with no width at all: not cut off, simply absent.
 * `StandControlsTest` measures every button at the widths real phones give it.
 */
@Composable
internal fun StandControls(
    summary: String,
    filterActive: Boolean,
    groupedBySource: Boolean,
    diversified: Boolean,
    showUnreadOnly: Boolean,
    isRefreshing: Boolean,
    canRefresh: Boolean,
    onOpenEdit: () -> Unit,
    onOpenFilter: () -> Unit,
    onToggleGrouped: () -> Unit,
    onToggleDiversified: () -> Unit,
    onToggleUnreadOnly: () -> Unit,
    onOpenClippings: () -> Unit,
    onRefresh: () -> Unit,
    onOpenSettings: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val listButtons: @Composable RowScope.() -> Unit = {
        IconButton(onClick = onOpenFilter) {
            Icon(
                Icons.Filled.FilterList,
                contentDescription = stringResource(DesignR.string.list_filter_region_topic),
                tint = activeTint(filterActive),
            )
        }
        IconButton(onClick = onToggleGrouped) {
            Icon(
                Icons.AutoMirrored.Filled.Sort,
                contentDescription = stringResource(
                    if (groupedBySource) DesignR.string.list_sort_grouped else DesignR.string.list_sort_newest,
                ),
                tint = activeTint(groupedBySource),
            )
        }
        IconButton(onClick = onToggleDiversified) {
            Icon(
                Icons.Filled.Shuffle,
                contentDescription = stringResource(
                    if (diversified) DesignR.string.list_mix_on else DesignR.string.list_mix_off,
                ),
                tint = activeTint(diversified),
            )
        }
        // The unread-only filter used to be reachable *only* by a two-finger
        // pinch on the list — no button, no menu, no accessibility action.
        // A function with no non-gesture route is a function a screen-reader
        // or switch-access user does not have (WCAG 2.5.1, Level A). The
        // pinch still works; it is no longer the only way in.
        IconButton(onClick = onToggleUnreadOnly) {
            Icon(
                if (showUnreadOnly) Icons.Filled.Visibility else Icons.Filled.VisibilityOff,
                contentDescription = stringResource(
                    if (showUnreadOnly) DesignR.string.list_showing_unread_only else DesignR.string.list_showing_all,
                ),
                tint = activeTint(showUnreadOnly),
            )
        }
        IconButton(onClick = onOpenClippings) {
            Icon(Icons.Filled.Bookmarks, contentDescription = stringResource(DesignR.string.list_open_clippings))
        }
    }

    BoxWithConstraints(modifier.fillMaxWidth()) {
        val oneLine = maxWidth >= ONE_LINE_MIN_WIDTH
        Column {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                // Weighted, so the summary gives way to the buttons and never the other way round.
                Text(
                    summary,
                    style = MaterialTheme.typography.titleLarge,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier
                        .weight(1f)
                        .clickable(onClickLabel = stringResource(DesignR.string.list_open_sources)) { onOpenEdit() }
                        .semantics { role = Role.Button }
                        .padding(vertical = Tokens.Spacing.xxs),
                )
                if (oneLine) listButtons()
                if (isRefreshing) {
                    // Resolved before the semantics block, which is not a composable scope.
                    val fetching = stringResource(DesignR.string.list_fetching)
                    CircularProgressIndicator(
                        modifier = Modifier
                            .padding(horizontal = 15.dp)
                            .size(18.dp)
                            .semantics { contentDescription = fetching },
                        strokeWidth = 2.dp,
                    )
                } else {
                    IconButton(onClick = onRefresh, enabled = canRefresh) {
                        Icon(Icons.Filled.Refresh, contentDescription = stringResource(DesignR.string.list_fetch_now))
                    }
                }
                IconButton(onClick = onOpenSettings) {
                    Icon(Icons.Filled.Settings, contentDescription = stringResource(DesignR.string.list_settings))
                }
            }
            if (!oneLine) {
                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                    content = listButtons,
                )
            }
        }
    }
}

/** Ink for a control that is currently shaping the list, quieter for one that is not. */
@Composable
private fun activeTint(active: Boolean) =
    if (active) MaterialTheme.colorScheme.onBackground else MaterialTheme.colorScheme.onSurfaceVariant
