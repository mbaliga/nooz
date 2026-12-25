package xyz.mdhv.riverwip.feature.reader

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import xyz.mdhv.riverwip.data.repo.ArticleRepository
import xyz.mdhv.riverwip.model.Item

/**
 * Loads the open story's text, one story at a time.
 *
 * The Stand loads the newest story while it rests at the edge, so another story
 * can be opened before that text arrives. Text that arrives for a story no
 * longer open is dropped here: it is still cached for later, but never shown
 * under someone else's headline.
 *
 * Call it from one thread; [scope] is the view model's.
 */
internal class ArticleLoader(
    private val scope: CoroutineScope,
    private val load: suspend (Item) -> ArticleRepository.ArticleText?,
    /** The open story's text is on screen. Told its length in characters. */
    private val onText: (Int) -> Unit = {},
) {
    private val _state = MutableStateFlow<ArticleUiState>(ArticleUiState.Loading)
    val state: StateFlow<ArticleUiState> = _state.asStateFlow()

    private var turn = 0

    fun open(item: Item) {
        val mine = ++turn
        _state.value = ArticleUiState.Loading
        scope.launch {
            val text = load(item)
            if (mine != turn) return@launch
            _state.value = if (text != null) {
                ArticleUiState.Loaded(text.paragraphs, text.fromCache)
            } else {
                ArticleUiState.Fallback(item.summary)
            }
            if (text != null) onText(text.paragraphs.sumOf { it.length })
        }
    }
}
