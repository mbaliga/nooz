package xyz.mdhv.riverwip.feature.reader

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import xyz.mdhv.riverwip.inference.Provenance
import xyz.mdhv.riverwip.inference.SynthesisRequest
import xyz.mdhv.riverwip.inference.SynthesisResult
import xyz.mdhv.riverwip.inference.TtsProvider
import java.io.File

/**
 * Nooz Cast's state (owner's ask: a natural on-device narrator for the full
 * body, not the robotic system-TTS "Play" the reader's own listen control
 * has) — the "tap, then wait, then either a result or an honest reason"
 * contract, over an on-device provider with no cloud fallback at all.
 */
sealed interface CastUiState {
    data object Idle : CastUiState
    data object Loading : CastUiState
    /**
     * [audioFile] is the rendered narration — always [Provenance.NATIVE];
     * Cast has no cloud path to mark otherwise (owner: "a private anchor
     * voice should never leave the device"). [skippedChunks] mirrors
     * [xyz.mdhv.riverwip.inference.SynthesisResult.Success.skippedChunks] — a
     * still-successful narration that's missing a piece of the article,
     * which is otherwise indistinguishable from a complete one.
     */
    data class Ready(val audioFile: File, val provenance: Provenance, val skippedChunks: Int = 0) : CastUiState
    /**
     * The provider ran but declined or errored — never silent (brief §3).
     * [needsSetup] distinguishes "the narration model isn't downloaded yet"
     * (actionable — point at Settings) from a genuine runtime error.
     */
    data class Unavailable(val reason: String, val needsSetup: Boolean = false) : CastUiState
}

/** Cast's own gate — the narration model is downloaded on its own, separately from any other model. */
internal const val CAST_NOT_CONFIGURED_REASON = "Nooz Cast won't work until the on-device narration model is downloaded."
internal const val CAST_STILL_LOADING_REASON = "This article is still loading."
internal const val CAST_NOTHING_TO_READ_REASON = "Nothing has flowed in the last day to read."

/**
 * Everything Nooz Cast knows about *what* it is reading and whether it can.
 *
 * Cast reads the article the reader has opened, or, on the Stand, a short
 * briefing of the day's lead stories. The Stand is not "no article": on a phone
 * the newest story always rests there as a peek at the edge, already loaded.
 * So [articleId] answers null for a resting peek, and the card's words come
 * from [readsArticle] rather than being fixed — a button that says "the day's
 * lead stories" and then reads out whichever story happens to be peeking is the
 * mistake this class exists to rule out.
 *
 * Three rules hold it together:
 *  - A result belongs to the subject it was asked for. Every change of subject
 *    moves [generation] on, and a synthesis that finishes late, against an older
 *    one, is dropped. Rendering takes long enough (an 86 MB model, a 173k-word
 *    dictionary) for that to be an ordinary thing to happen, not a rare one.
 *  - Changing the subject always leaves a state someone can act on, never a
 *    spinner whose request has just been dropped.
 *  - "Needs setup" is a fact about the disk, so it is looked up again
 *    ([recheckSetup]) rather than remembered: a reader who downloads the model
 *    comes back to a card that works, without restarting the app.
 *
 * On the main thread throughout, like the view model that owns it.
 */
class CastController(
    private val scope: CoroutineScope,
    private val provider: TtsProvider,
    /** The article being read, or null on the Stand (a resting peek is not being read). */
    private val articleId: () -> String?,
    /** That article's text, or null while it is still loading. */
    private val articleText: () -> String?,
    /** The Stand's briefing, or blank when nothing has flowed. */
    private val briefing: () -> String,
) {
    private val _state = MutableStateFlow<CastUiState>(CastUiState.Idle)
    val state: StateFlow<CastUiState> = _state

    private var subject: String? = null
    private var generation = 0

    /** True when a tap would read the open article, false when it would read the briefing. */
    val readsArticle: Boolean get() = articleId() != null

    /** Call whenever an article may have been opened, closed or picked up from its resting peek. */
    fun subjectChanged() {
        val now = articleId()
        if (now == subject) return
        subject = now
        generation++
        if (!needsSetup()) _state.value = CastUiState.Idle
    }

    /** Call when Cast's card appears: the model may have been downloaded or deleted since. */
    fun recheckSetup() {
        if (_state.value is CastUiState.Loading) return
        scope.launch {
            val available = provider.isAvailable()
            if (!available && _state.value !is CastUiState.Loading) {
                _state.value = CastUiState.Unavailable(CAST_NOT_CONFIGURED_REASON, needsSetup = true)
            } else if (available && needsSetup()) {
                _state.value = CastUiState.Idle
            }
        }
    }

    fun request() {
        if (_state.value is CastUiState.Loading) return
        subjectChanged()
        val mine = generation
        _state.value = CastUiState.Loading
        scope.launch {
            val outcome = narrate()
            if (mine == generation) _state.value = outcome
        }
    }

    private suspend fun narrate(): CastUiState {
        val forArticle = readsArticle
        // Taken before the first suspension, so it is the text of the subject
        // that was tapped and not of whatever is open once the check returns.
        val text = if (forArticle) articleText() else briefing()
        if (!provider.isAvailable()) return CastUiState.Unavailable(CAST_NOT_CONFIGURED_REASON, needsSetup = true)
        if (text.isNullOrBlank()) {
            return CastUiState.Unavailable(if (forArticle) CAST_STILL_LOADING_REASON else CAST_NOTHING_TO_READ_REASON)
        }
        return when (val result = provider.synthesize(SynthesisRequest(text))) {
            is SynthesisResult.Success -> CastUiState.Ready(result.audioFile, result.provenance, result.skippedChunks)
            is SynthesisResult.Failed -> CastUiState.Unavailable(result.reason)
        }
    }

    private fun needsSetup(): Boolean = (_state.value as? CastUiState.Unavailable)?.needsSetup == true
}
