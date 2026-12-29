package io.github.priyanshuiron.paisapilot.share

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream

// The same as `limits` in shared/capture.json.
internal const val MAX_FILE_BYTES = 5 * 1024 * 1024
internal const val MAX_FILES = 10

/** The names Android gives CSV and Excel files. The manifest lists the same ones. */
internal val TABLE_TYPES = listOf(
    "text/csv",
    "text/comma-separated-values",
    "application/csv",
    "application/vnd.ms-excel",
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
)

/** For the phone's file list. Downloads are often plain text or have no kind, and Dart checks. */
internal val CHOOSABLE_TYPES =
    (listOf("application/pdf") + TABLE_TYPES + listOf("text/plain", "application/octet-stream"))
        .toTypedArray()

/** More than Dart reads, so that it can tell when a message is too long. */
internal const val MAX_MESSAGE = 4001

/**
 * The words of one message that the person shared, or null for any other intent. Empty if there are
 * none to read, so that the person is told. Any app can send this, so Dart only shows what it finds.
 */
internal fun messageIn(action: String?, type: String?, words: () -> CharSequence?): String? {
    if (action != "android.intent.action.SEND" || type != "text/plain") return null
    return try {
        words()?.take(MAX_MESSAGE)?.toString().orEmpty()
    } catch (_: RuntimeException) {
        ""
    }
}

internal class FileDetails(val name: String?, val modifiedAt: Long?)

/** One file another app shared. Nothing is read before it is asked for. */
internal class SharedItem(
    val scheme: String?,
    val authority: String?,
    val details: () -> FileDetails,
    val open: () -> InputStream?,
)

internal fun isShare(action: String?, type: String?): Boolean =
    (action == "android.intent.action.SEND" || action == "android.intent.action.SEND_MULTIPLE") &&
        (type?.startsWith("image/") == true || type == "application/pdf" || type in TABLE_TYPES)

/**
 * One row for each file, with its bytes if it could be read. Any app can start a share, so only
 * other apps' content is opened: never a path, and never this app's own files.
 */
internal fun readShared(items: List<SharedItem>, ownPackage: String): List<Map<String, Any?>> =
    items.mapIndexed { index, item ->
        val authority = item.authority?.substringAfterLast('@')
        val allowed = index < MAX_FILES && item.scheme == "content" && authority != null &&
            authority != ownPackage && !authority.startsWith("$ownPackage.")
        if (allowed) read(item) else emptyMap()
    }

// An error message could name the file, so only the fact that it failed is passed on.
private fun read(item: SharedItem): Map<String, Any?> = try {
    val bytes = item.open()?.use(::upToLimit)
    when {
        bytes == null -> emptyMap()
        bytes.size > MAX_FILE_BYTES -> mapOf("tooBig" to true)
        else -> {
            val details = item.details()
            mapOf("bytes" to bytes, "name" to details.name, "modified" to details.modifiedAt)
        }
    }
} catch (_: IOException) {
    emptyMap()
} catch (_: RuntimeException) {
    emptyMap()
}

/** Stops one byte past the limit, however long the other app keeps writing. */
private fun upToLimit(from: InputStream): ByteArray {
    val out = ByteArrayOutputStream()
    val buffer = ByteArray(64 * 1024)
    while (out.size() <= MAX_FILE_BYTES) {
        val count = from.read(buffer, 0, minOf(buffer.size, MAX_FILE_BYTES + 1 - out.size()))
        if (count <= 0) break
        out.write(buffer, 0, count)
    }
    return out.toByteArray()
}

/** Milliseconds since 1970, from whichever of Android's columns is filled in. */
internal fun dateIn(columns: Map<String, Long>): Long? =
    listOf("datetaken" to 1L, "last_modified" to 1L, "date_modified" to 1000L)
        .firstNotNullOfOrNull { (name, unit) -> columns[name]?.takeIf { it > 0 }?.times(unit) }

internal fun itemsIn(intent: Intent, resolver: ContentResolver): List<SharedItem> {
    if (!isShare(intent.action, intent.type)) return emptyList()
    val uris = try {
        if (intent.action == Intent.ACTION_SEND) listOf(streamIn(intent)) else streamsIn(intent)
    } catch (_: RuntimeException) {
        // Another app's extras can hold anything.
        emptyList()
    }
    return itemsOf(uris.filterNotNull(), resolver)
}

/** What the person chose in the phone's file list. */
internal fun chosenIn(data: Intent, resolver: ContentResolver): List<SharedItem> {
    val clip = data.clipData
    val uris = if (clip == null) listOf(data.data) else List(clip.itemCount) { clip.getItemAt(it).uri }
    return itemsOf(uris.filterNotNull(), resolver)
}

private fun itemsOf(uris: List<Uri>, resolver: ContentResolver) = uris.map { uri ->
    SharedItem(uri.scheme, uri.authority, { detailsOf(uri, resolver) }) {
        resolver.openInputStream(uri)
    }
}

@Suppress("DEPRECATION")
private fun streamIn(intent: Intent): Uri? =
    if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
    else intent.getParcelableExtra(Intent.EXTRA_STREAM)

@Suppress("DEPRECATION")
private fun streamsIn(intent: Intent): List<Uri?> =
    (if (Build.VERSION.SDK_INT >= 33) {
        intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
    } else {
        intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
    }).orEmpty()

private fun detailsOf(uri: Uri, resolver: ContentResolver): FileDetails = try {
    resolver.query(uri, null, null, null, null)?.use { row ->
        if (!row.moveToFirst()) return@use null
        val name = row.getColumnIndex("_display_name").takeIf { it >= 0 }?.let(row::getString)
        val dates = listOf("datetaken", "last_modified", "date_modified")
            .mapNotNull { column ->
                row.getColumnIndex(column).takeIf { it >= 0 }?.let { column to row.getLong(it) }
            }
        FileDetails(name, dateIn(dates.toMap()))
    }
} catch (_: RuntimeException) {
    null
} ?: FileDetails(null, null)
