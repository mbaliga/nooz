package xyz.mdhv.riverwip.data.repo

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import xyz.mdhv.riverwip.data.db.ReadEventDao
import xyz.mdhv.riverwip.data.mapping.toDomain
import xyz.mdhv.riverwip.data.mapping.toEntity
import xyz.mdhv.riverwip.model.DwellBucket
import xyz.mdhv.riverwip.model.ReadEvent

/**
 * Records reads (brief §3/§4): coarse [DwellBucket] only, never a precise
 * duration. [viaRiver] records whether the open came from the river surface.
 */
class ReadEventRepository(
    private val dao: ReadEventDao,
    private val clock: () -> Long = { System.currentTimeMillis() },
) {
    /** Records one open and returns its row, so the same open can be graded later (see [grade]). */
    suspend fun record(itemId: String, dwellBucket: DwellBucket, viaRiver: Boolean): Long =
        dao.insert(ReadEvent(itemId, clock(), dwellBucket, viaRiver).toEntity())

    /** How far that open went, once it is known. Never a second row: one open is one event. */
    suspend fun grade(eventId: Long, dwellBucket: DwellBucket) = dao.setDwellBucket(eventId, dwellBucket.key)

    /** Every recorded read, for the user's own data export (brief §4: their trace is theirs). */
    suspend fun allOnce(): List<ReadEvent> = dao.allOnce().map { it.toDomain() }

    /** Live version of [allOnce] (the Stand's day-mix bar reflects a read the moment it happens). */
    fun observeAll(): Flow<List<ReadEvent>> = dao.observeAll().map { list -> list.map { it.toDomain() } }
}
