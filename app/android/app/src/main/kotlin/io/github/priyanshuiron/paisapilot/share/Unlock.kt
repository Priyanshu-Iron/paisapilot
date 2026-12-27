package io.github.priyanshuiron.paisapilot.share

import android.graphics.pdf.LoadParams
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.ParcelFileDescriptor
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import java.io.FileDescriptor
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException

/** The file can't be opened here, whatever the password is. */
internal class CannotUnlock : Exception()

/**
 * The same file without its password, or null if [password] is wrong. Banks lock PDFs, and some
 * lock Excel files.
 */
internal fun unlock(bytes: ByteArray, password: String): ByteArray? = when {
    !bytes.startsWith("%PDF-") -> unlockExcel(bytes, password)
    Build.VERSION.SDK_INT >= 35 -> unlockPdf(bytes, password)
    else -> throw CannotUnlock()
}

private fun ByteArray.startsWith(text: String) =
    size >= text.length && text.indices.all { this[it] == text[it].code.toByte() }

/** Android opens it and writes the copy. Both are only in memory, never in a file. */
@androidx.annotation.RequiresApi(35)
private fun unlockPdf(bytes: ByteArray, password: String): ByteArray? = try {
    inMemory { locked ->
        FileOutputStream(locked).write(bytes)
        val params = LoadParams.Builder().setPassword(password).build()
        PdfRenderer(ParcelFileDescriptor.dup(locked), params).use { pdf ->
            inMemory { open ->
                ParcelFileDescriptor.dup(open).use { pdf.write(it, true) }
                val size = Os.fstat(open).st_size
                if (size !in 1..MAX_FILE_BYTES.toLong()) throw CannotUnlock()
                Os.lseek(open, 0, OsConstants.SEEK_SET)
                FileInputStream(open).readBytes()
            }
        }
    }
} catch (_: SecurityException) {
    null
} catch (_: IOException) {
    throw CannotUnlock()
} catch (_: ErrnoException) {
    throw CannotUnlock()
} catch (_: IllegalStateException) {
    throw CannotUnlock()
}

@androidx.annotation.RequiresApi(30)
private fun <T> inMemory(use: (FileDescriptor) -> T): T {
    val file = Os.memfd_create("statement", 0)
    try {
        return use(file)
    } finally {
        Os.close(file)
    }
}
