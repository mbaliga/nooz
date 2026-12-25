package xyz.mdhv.riverwip.feature.reader

import android.animation.ValueAnimator
import android.media.MediaPlayer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.text.format.DateUtils
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.FlashOn
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.RecordVoiceOver
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material.icons.filled.VoiceOverOff
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import xyz.mdhv.riverwip.design.DisplayFontFamily
import xyz.mdhv.riverwip.design.R as DesignR
import xyz.mdhv.riverwip.design.SectionHeading
import xyz.mdhv.riverwip.design.Tokens
import xyz.mdhv.riverwip.inference.Provenance
import xyz.mdhv.riverwip.model.FlashDesk
import xyz.mdhv.riverwip.model.Item
import java.io.File
import java.util.Locale

/**
 * Nooz Flash: a live ticker of the stories that matter, opening into a deck of
 * one story per screen.
 *
 * It used to ask a language model to squeeze the whole day into ten words and
 * then, on "go deeper", expanded the card into every headline at once. That
 * needed a downloaded model or an API key, often just showed the headlines back,
 * and was one tall box rather than a news flash. Now:
 *
 *  - The **ticker** is a slim tape of the stories two or more of the reader's
 *    own sources are carrying ([FlashDesk] holds the rule; the strip says it out
 *    loud). It updates as feeds bring items in. Nothing pushes or notifies: the
 *    app still never interrupts, so "as it comes in" means as the app's own
 *    refresh brings it in.
 *  - Tapping it opens the **deck**: one story per screen, trimmed to something
 *    that reads in about 15 seconds, with the sources that carried it named. The
 *    deck has an explicit last card, never an endless feed.
 *
 * No model, no key and no network are involved, so there is nothing to set up.
 * The ticker stands still for readers who have turned animations off.
 */
@Composable
fun FlashCard(vm: ReaderViewModel, onOpenItem: (Item) -> Unit, modifier: Modifier = Modifier) {
    CardShell(modifier) { FlashCardBody(vm, onOpenItem) }
}

/** Shared bordered/rounded shell for the Stand's Flash/Cast slot (owner: "same visual slot Flash occupies today") — one silhouette whether it holds one piece or both. */
@Composable
private fun CardShell(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(Tokens.Radius.md))
            .border(BorderStroke(Tokens.Border.thin, MaterialTheme.colorScheme.outlineVariant), RoundedCornerShape(Tokens.Radius.md))
            .padding(Tokens.Spacing.sm),
        content = content,
    )
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun FlashCardBody(vm: ReaderViewModel, onOpenItem: (Item) -> Unit) {
    val desk by vm.flashDesk.collectAsStateWithLifecycle()
    val titles by vm.sourceTitles.collectAsStateWithLifecycle()
    var deckOpen by remember { mutableStateOf(false) }

    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Tokens.Spacing.xs)) {
        Icon(
            Icons.Filled.FlashOn,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.onBackground,
            modifier = Modifier.size(18.dp),
        )
        SectionHeading("Nooz Flash", color = MaterialTheme.colorScheme.onBackground)
    }

    if (desk.deck.isEmpty()) {
        Text(
            stringResource(DesignR.string.flash_ticker_empty),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(top = Tokens.Spacing.xxs),
        )
    } else {
        val openLabel = stringResource(DesignR.string.flash_open_deck)
        // Animations switched off in system settings: stand still on the lead
        // story instead of scrolling.
        val animated = remember { ValueAnimator.areAnimatorsEnabled() }
        Column(
            Modifier
                .fillMaxWidth()
                .clickable(onClickLabel = openLabel) { deckOpen = true }
                .padding(top = Tokens.Spacing.xxs),
        ) {
            when {
                desk.ticker.isEmpty() -> Text(
                    stringResource(DesignR.string.flash_ticker_none_corroborated),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                animated -> Text(
                    desk.ticker.joinToString(TICKER_SEPARATOR) { it.lead.title.trim() },
                    style = MaterialTheme.typography.titleMedium.copy(fontFamily = DisplayFontFamily),
                    maxLines = 1,
                    softWrap = false,
                    modifier = Modifier
                        .fillMaxWidth()
                        .basicMarquee(iterations = Int.MAX_VALUE, initialDelayMillis = 1_000, velocity = 40.dp),
                )
                else -> Text(
                    if (desk.ticker.size > 1) {
                        stringResource(DesignR.string.flash_ticker_static, desk.ticker.first().lead.title.trim(), desk.ticker.size - 1)
                    } else {
                        desk.ticker.first().lead.title.trim()
                    },
                    style = MaterialTheme.typography.titleMedium.copy(fontFamily = DisplayFontFamily),
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Row(
                Modifier.fillMaxWidth().padding(top = Tokens.Spacing.xxs),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                // The rule, stated where it applies, so "important" is something
                // the reader can check rather than take on trust.
                Text(
                    stringResource(DesignR.string.flash_ticker_rule),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    stringResource(DesignR.string.flash_see_all, desk.storyCount),
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.Bold,
                    color = MaterialTheme.colorScheme.onBackground,
                )
            }
        }
    }

    if (deckOpen) {
        FlashDeckDialog(
            desk = desk,
            titles = titles,
            onClose = { deckOpen = false },
            onOpenItem = { item ->
                deckOpen = false
                onOpenItem(item)
            },
        )
    }
}

private const val TICKER_SEPARATOR = "   \u2022   "

/** Full-screen deck: one story per screen, swipe up for the next, a last card that says it is the last. */
@Composable
private fun FlashDeckDialog(
    desk: FlashDesk.Desk,
    titles: Map<String, String>,
    onClose: () -> Unit,
    onOpenItem: (Item) -> Unit,
) {
    Dialog(onDismissRequest = onClose, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
            val pager = rememberPagerState { desk.deck.size + 1 }
            Box(Modifier.fillMaxSize()) {
                VerticalPager(state = pager, modifier = Modifier.fillMaxSize()) { page ->
                    if (page < desk.deck.size) {
                        FlashStoryPage(
                            story = desk.deck[page],
                            position = page + 1,
                            total = desk.deck.size,
                            titles = titles,
                            onOpenItem = onOpenItem,
                        )
                    } else {
                        FlashEndPage(desk = desk, onClose = onClose)
                    }
                }
                IconButton(onClick = onClose, modifier = Modifier.align(Alignment.TopEnd).padding(Tokens.Spacing.xs)) {
                    Icon(Icons.Filled.Close, contentDescription = stringResource(DesignR.string.flash_close))
                }
            }
        }
    }
}

@Composable
private fun FlashStoryPage(
    story: FlashDesk.Story,
    position: Int,
    total: Int,
    titles: Map<String, String>,
    onOpenItem: (Item) -> Unit,
) {
    val lead = story.lead
    val summary = FlashDesk.readable(lead.summary)
    val spoken = if (summary.isBlank()) lead.title else "${lead.title}. $summary"
    val seconds = FlashDesk.readSeconds("${lead.title} $summary")
    val names = story.sourceIds.map { titles[it] ?: it }
    val whenText = DateUtils.getRelativeTimeSpanString(
        story.publishedAt,
        System.currentTimeMillis(),
        DateUtils.MINUTE_IN_MILLIS,
    ).toString()

    Column(
        // Scrolls only when a large text size makes one story taller than the
        // screen; a drag it does not need goes on to the pager and turns the card.
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = Tokens.Spacing.lg, vertical = Tokens.Spacing.xxl),
        verticalArrangement = Arrangement.Center,
    ) {
        Text(
            stringResource(DesignR.string.flash_card_position, position, total, seconds),
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Spacer(Modifier.height(Tokens.Spacing.md))
        Text(lead.title.trim(), style = MaterialTheme.typography.headlineMedium.copy(fontFamily = DisplayFontFamily))
        if (summary.isNotBlank()) {
            Spacer(Modifier.height(Tokens.Spacing.md))
            Text(summary, style = MaterialTheme.typography.bodyLarge)
        }
        Spacer(Modifier.height(Tokens.Spacing.md))
        // Who carried it is the whole basis for it being here, so it is always shown.
        Text(
            if (names.size >= 2) {
                stringResource(DesignR.string.flash_card_carried, names.joinToString(", "))
            } else {
                stringResource(DesignR.string.flash_card_source_time, names.firstOrNull().orEmpty(), whenText)
            },
            style = MaterialTheme.typography.labelLarge,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Row(
            Modifier.fillMaxWidth().padding(top = Tokens.Spacing.sm),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            TextButton(onClick = { onOpenItem(lead) }) {
                Text(stringResource(DesignR.string.flash_card_read), fontWeight = FontWeight.Bold)
            }
            Spacer(Modifier.weight(1f))
            PlayTextButton(text = spoken, playLabel = stringResource(DesignR.string.flash_card_listen))
        }
        Spacer(Modifier.height(Tokens.Spacing.lg))
        Text(
            stringResource(DesignR.string.flash_card_swipe),
            style = MaterialTheme.typography.labelSmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@Composable
private fun FlashEndPage(desk: FlashDesk.Desk, onClose: () -> Unit) {
    Column(
        Modifier.fillMaxSize().padding(horizontal = Tokens.Spacing.lg, vertical = Tokens.Spacing.xxl),
        verticalArrangement = Arrangement.Center,
    ) {
        Text(
            stringResource(DesignR.string.flash_end_title),
            style = MaterialTheme.typography.headlineMedium.copy(fontFamily = DisplayFontFamily),
        )
        Spacer(Modifier.height(Tokens.Spacing.md))
        // The denominator: every story in the window and the sources behind them,
        // never "all the news".
        Text(
            if (desk.storyCount > desk.deck.size) {
                stringResource(DesignR.string.flash_end_capped, desk.deck.size, desk.storyCount, desk.sourceCount)
            } else {
                stringResource(DesignR.string.flash_end_all, desk.sourceCount, desk.storyCount)
            },
            style = MaterialTheme.typography.bodyLarge,
        )
        TextButton(onClick = onClose, modifier = Modifier.padding(top = Tokens.Spacing.md)) {
            Text(stringResource(DesignR.string.flash_close), fontWeight = FontWeight.Bold)
        }
    }
}

/**
 * Nooz Cast's own card (owner: a natural on-device narrator, own gate, own
 * icon). It says what it will read: a short briefing of the day's lead stories
 * on the Stand, or the open article when one is open beside the list (the
 * two-pane layout). See [CastController].
 */
@Composable
private fun CastCardBody(vm: ReaderViewModel, onOpenSetup: () -> Unit) {
    val state by vm.castState.collectAsStateWithLifecycle()
    val readsArticle = vm.castReadsArticle
    LaunchedEffect(Unit) { vm.recheckCastSetup() }

    val notConfigured = (state as? CastUiState.Unavailable)?.needsSetup == true
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Tokens.Spacing.xs)) {
        Icon(
            if (notConfigured) Icons.Filled.VoiceOverOff else Icons.Filled.RecordVoiceOver,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.onBackground,
            modifier = Modifier.size(18.dp),
        )
        SectionHeading("Nooz Cast", color = MaterialTheme.colorScheme.onBackground)
    }
    when (val s = state) {
        is CastUiState.Idle -> Row(
            modifier = Modifier
                .fillMaxWidth()
                .clickable(
                    onClickLabel = stringResource(
                        if (readsArticle) DesignR.string.cast_action_narrate else DesignR.string.cast_action_briefing,
                    ),
                ) { vm.requestCast() }
                .padding(top = Tokens.Spacing.xxs),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                stringResource(if (readsArticle) DesignR.string.cast_tap_to_hear else DesignR.string.cast_tap_to_hear_briefing),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.weight(1f),
            )
        }
        is CastUiState.Loading -> Row(
            modifier = Modifier.padding(top = Tokens.Spacing.xs),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Tokens.Spacing.sm),
        ) {
            CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
            Text(
                stringResource(if (readsArticle) DesignR.string.cast_narrating else DesignR.string.cast_narrating_briefing),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        is CastUiState.Ready -> Column(Modifier.padding(top = Tokens.Spacing.xxs)) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(Tokens.Spacing.sm),
            ) {
                // Always on-device (owner: "a private anchor voice should
                // never leave the device") — no cloud branch to show, unlike
                // Flash's.
                Text(stringResource(DesignR.string.provenance_on_device), style = MaterialTheme.typography.labelSmall, color = Tokens.Color.provenanceNative)
                Spacer(Modifier.weight(1f))
                PlayAudioFileButton(audioFile = s.audioFile)
            }
            // A skipped chunk still produces a playable file (brief §3: a
            // narration cut short is still narration) — but silently, unless
            // said here, it's indistinguishable from a complete one.
            if (s.skippedChunks > 0) {
                Text(
                    stringResource(DesignR.string.cast_partial_narration),
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(top = Tokens.Spacing.xxs),
                )
            }
        }
        is CastUiState.Unavailable -> Column(Modifier.padding(top = Tokens.Spacing.xxs)) {
            Text(
                s.reason,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            if (s.needsSetup) {
                Text(
                    stringResource(DesignR.string.cast_setup_link),
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.Bold,
                    color = MaterialTheme.colorScheme.onBackground,
                    modifier = Modifier
                        .clickable(onClickLabel = stringResource(DesignR.string.cast_action_setup)) { onOpenSetup() }
                        .padding(top = Tokens.Spacing.xxs),
                )
            }
        }
    }
}

/** Nooz Cast alone, same standalone look Flash gets from [FlashCard] — used when Cast is on but Flash isn't. */
@Composable
fun CastCard(vm: ReaderViewModel, onOpenSetup: () -> Unit, modifier: Modifier = Modifier) {
    CardShell(modifier) { CastCardBody(vm, onOpenSetup) }
}

/**
 * The Stand's Flash/Cast slot (owner: "if both are enabled, they should
 * appear as a two piece button where Nooz Flash currently appears"). Both on
 * shares one card, split by a divider into two independently-tappable
 * pieces — stacked, not side-by-side, since either piece's own expanded
 * content (Flash's headline list, Cast's playback row) wants the card's full
 * width, not a half column. Either flag alone falls back to that feature's
 * own standalone card, unchanged from today; neither renders nothing, same
 * as the plain `if (noozFlashEnabled)` guard this replaced.
 */
@Composable
fun NoozBroadcastCard(
    vm: ReaderViewModel,
    noozFlashEnabled: Boolean,
    noozCastEnabled: Boolean,
    onOpenSetup: () -> Unit,
    onOpenItem: (Item) -> Unit,
    modifier: Modifier = Modifier,
) {
    when {
        noozFlashEnabled && noozCastEnabled -> CardShell(modifier) {
            FlashCardBody(vm, onOpenItem)
            HorizontalDivider(
                modifier = Modifier.padding(vertical = Tokens.Spacing.sm),
                color = MaterialTheme.colorScheme.outlineVariant,
            )
            CastCardBody(vm, onOpenSetup)
        }
        noozFlashEnabled -> FlashCard(vm = vm, onOpenItem = onOpenItem, modifier = modifier)
        noozCastEnabled -> CastCard(vm = vm, onOpenSetup = onOpenSetup, modifier = modifier)
    }
}

/**
 * Ensures at most one of the app's audio controls is ever audible at once.
 * Three independent call sites — Flash's "Play the flash aloud",
 * the reader's own per-article "listen" (both [PlayTextButton], OS TTS), and
 * Nooz Cast's rendered-WAV narration ([PlayAudioFileButton]) — each keep
 * fully local playback state with no shared coordination, so starting any one
 * used to leave whichever other was already playing running underneath it,
 * audibly overlapping. Keyed by an opaque per-composable-instance token
 * (`remember { Any() }`) rather than by the stop lambda itself, since a fresh
 * lambda is created on every recomposition and wouldn't compare equal to the
 * one already registered.
 */
private object AudioPlaybackCoordinator {
    private var activeToken: Any? = null
    private var activeStop: (() -> Unit)? = null

    /** Stops whatever else is currently playing (if anything else), then registers [stop] as the new active player. */
    fun requestStart(token: Any, stop: () -> Unit) {
        if (activeToken !== token) activeStop?.invoke()
        activeToken = token
        activeStop = stop
    }

    /** Called when [token]'s own player stops (tapped again, finished naturally, or disposed) — a no-op if something else has since taken over. */
    fun release(token: Any) {
        if (activeToken === token) {
            activeToken = null
            activeStop = null
        }
    }
}

/**
 * Reads [text] aloud on tap via the device's own text-to-speech engine —
 * entirely on-device, no network. Shared by Nooz Flash's own "Play" (a ten-word
 * line) and the reader's per-article "listen" control (the full body text) —
 * same engine, same on/stop behaviour either way. Tapping again while
 * speaking stops it early.
 */
@Composable
fun PlayTextButton(text: String, playLabel: String, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val token = remember { Any() }
    var engine by remember { mutableStateOf<TextToSpeech?>(null) }
    var speaking by remember { mutableStateOf(false) }

    DisposableEffect(context) {
        val instance = TextToSpeech(context) { }
        instance.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) { speaking = true }
            override fun onDone(utteranceId: String?) { speaking = false; AudioPlaybackCoordinator.release(token) }
            override fun onError(utteranceId: String?) { speaking = false; AudioPlaybackCoordinator.release(token) }
        })
        engine = instance
        onDispose {
            AudioPlaybackCoordinator.release(token)
            instance.stop()
            instance.shutdown()
            engine = null
        }
    }

    IconButton(
        modifier = modifier,
        onClick = {
            val tts = engine ?: return@IconButton
            if (speaking) {
                tts.stop()
                speaking = false
                AudioPlaybackCoordinator.release(token)
            } else {
                AudioPlaybackCoordinator.requestStart(token) { tts.stop(); speaking = false }
                tts.setLanguage(Locale.getDefault())
                // TextToSpeech.speak has a per-call length ceiling on some OEM
                // engines (historically ~4000 chars); QUEUE_ADD across chunks
                // plays them back to back as one continuous read instead of
                // truncating a long article.
                for ((index, chunk) in text.chunked(TTS_CHUNK_CHARS).withIndex()) {
                    val mode = if (index == 0) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
                    tts.speak(chunk, mode, null, "nooz-tts-$index")
                }
            }
        },
    ) {
        Icon(
            if (speaking) Icons.Filled.Stop else Icons.Filled.PlayArrow,
            contentDescription = if (speaking) "Stop reading aloud" else playLabel,
            tint = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

private const val TTS_CHUNK_CHARS = 3_800

/**
 * Plays a rendered Nooz Cast narration file on tap (its own "Ready" state) —
 * real playback via [MediaPlayer] of a real synthesized file
 * ([xyz.mdhv.riverwip.inference.local.LocalKokoroTtsProvider]'s own doc
 * comment covers the synthesis step upstream of this control). [audioFile]
 * lives in the cache directory, which the OS is free to reclaim at any time —
 * setDataSource/prepare are wrapped rather than trusted, so a file reclaimed
 * out from under a stale "Ready" state fails cleanly instead of crashing.
 */
@Composable
private fun PlayAudioFileButton(audioFile: File, modifier: Modifier = Modifier) {
    val token = remember { Any() }
    var player by remember { mutableStateOf<MediaPlayer?>(null) }
    var playing by remember { mutableStateOf(false) }

    DisposableEffect(audioFile) {
        onDispose {
            AudioPlaybackCoordinator.release(token)
            player?.release()
            player = null
        }
    }

    IconButton(
        modifier = modifier,
        onClick = {
            val current = player
            if (playing && current != null) {
                current.stop()
                current.release()
                player = null
                playing = false
                AudioPlaybackCoordinator.release(token)
            } else {
                runCatching {
                    MediaPlayer().apply {
                        setDataSource(audioFile.absolutePath)
                        setOnCompletionListener {
                            it.release()
                            player = null
                            playing = false
                            AudioPlaybackCoordinator.release(token)
                        }
                        setOnErrorListener { mp, _, _ ->
                            mp.release()
                            player = null
                            playing = false
                            AudioPlaybackCoordinator.release(token)
                            true
                        }
                        prepare()
                    }
                }.onSuccess { newPlayer ->
                    AudioPlaybackCoordinator.requestStart(token) {
                        newPlayer.stop()
                        newPlayer.release()
                        player = null
                        playing = false
                    }
                    newPlayer.start()
                    player = newPlayer
                    playing = true
                }
                // A reclaimed cache file, a corrupt WAV, or any other
                // setDataSource/prepare failure leaves player/playing exactly
                // as they were (null/false) rather than crashing the reader —
                // the button is simply tappable again, not stuck.
            }
        },
    ) {
        Icon(
            if (playing) Icons.Filled.Stop else Icons.Filled.PlayArrow,
            contentDescription = if (playing) "Stop the narration" else "Play the narration",
            tint = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}
