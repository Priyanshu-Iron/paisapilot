package io.github.priyanshuiron.paisapilot.share

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.security.GeneralSecurityException
import java.security.MessageDigest
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * Opens an .xlsx that Excel 2010 or later locked with a password ("agile encryption" in Microsoft's
 * MS-OFFCRYPTO). Null if [password] is wrong. Any other kind of file can't be unlocked.
 */
internal fun unlockExcel(bytes: ByteArray, password: String): ByteArray? = try {
    val parts = CompoundFile(bytes)
    val info = parts.stream("EncryptionInfo")
    // Version 4.4, then 4 bytes that are always the same, then XML.
    if (info.size < 8 || info[0].toInt() != 4 || info[2].toInt() != 4) throw CannotUnlock()
    AgileLock(String(info, 8, info.size - 8)).open(parts.stream("EncryptedPackage"), password)
} catch (_: GeneralSecurityException) {
    throw CannotUnlock()
} catch (_: RuntimeException) {
    // Damaged files point anywhere.
    throw CannotUnlock()
}

private class AgileLock(xml: String) {
    private class Part(tag: String) {
        private val values = Regex("""(\w+)="([^"]*)"""").findAll(tag)
            .associate { it.groupValues[1] to it.groupValues[2] }

        fun text(name: String) = values[name] ?: throw CannotUnlock()
        fun number(name: String) = text(name).toInt()
        fun bytes(name: String): ByteArray = Base64.getDecoder().decode(text(name))

        val salt = bytes("saltValue")
        val blockSize = number("blockSize")
        val keySize = number("keyBits") / 8
        private val hashName = when (val name = text("hashAlgorithm")) {
            "SHA1", "SHA-1" -> "SHA-1"
            "SHA256" -> "SHA-256"
            "SHA384" -> "SHA-384"
            "SHA512" -> "SHA-512"
            else -> throw CannotUnlock()
        }

        init {
            val known = text("cipherAlgorithm") == "AES" && blockSize == 16 &&
                text("cipherChaining") == "ChainingModeCBC" && keySize in setOf(16, 24, 32)
            if (!known) throw CannotUnlock()
        }

        fun digest(): MessageDigest = MessageDigest.getInstance(hashName)

        fun decrypt(key: ByteArray, iv: ByteArray, from: ByteArray): ByteArray =
            Cipher.getInstance("AES/CBC/NoPadding").run {
                init(Cipher.DECRYPT_MODE, SecretKeySpec(key, "AES"), IvParameterSpec(iv))
                doFinal(from)
            }
    }

    private val data = Part(tag(xml, "keyData"))
    private val lock = Part(tag(xml, "encryptedKey"))

    private fun tag(xml: String, name: String) =
        Regex("""<(?:\w+:)?$name\s[^>]*>""").find(xml)?.value ?: throw CannotUnlock()

    fun open(locked: ByteArray, password: String): ByteArray? {
        val spins = lock.number("spinCount")
        // Excel uses 100,000. A made-up file could ask for hours.
        if (spins !in 0..1_000_000) throw CannotUnlock()
        val digest = lock.digest()
        var hash = digest.digest(lock.salt + password.toByteArray(Charsets.UTF_16LE))
        for (i in 0 until spins) {
            digest.update(littleEndian(i))
            hash = digest.digest(hash)
        }
        fun part(name: String, purpose: Long): ByteArray {
            val key = digest.digest(hash + ByteBuffer.allocate(8).putLong(purpose).array())
            return lock.decrypt(key.fit(lock.keySize), lock.salt.fit(16), lock.bytes(name))
        }

        val sample = part("encryptedVerifierHashInput", 0xfea7d2763b4b9e79uL.toLong())
        val expected = part("encryptedVerifierHashValue", 0xd7aa0f6d3061344euL.toLong())
        val actual = digest.digest(sample.copyOf(lock.salt.size))
        if (!MessageDigest.isEqual(actual, expected.copyOf(actual.size))) return null
        val key = part("encryptedKeyValue", 0x146e0be7abacd0d6uL.toLong()).copyOf(data.keySize)

        val size = ByteBuffer.wrap(locked).order(ByteOrder.LITTLE_ENDIAN).getLong()
        if (size !in 1L..locked.size - 8L) throw CannotUnlock()
        val open = ByteBuffer.allocate(size.toInt())
        val dataDigest = data.digest()
        var piece = 0
        while (open.hasRemaining()) {
            val from = 8 + piece * PIECE
            val iv = dataDigest.digest(data.salt + littleEndian(piece++)).fit(16)
            val plain = data.decrypt(key, iv, locked.copyOfRange(from, minOf(from + PIECE, locked.size)))
            open.put(plain, 0, minOf(plain.size, open.remaining()))
        }
        return open.array()
    }

    private fun littleEndian(number: Int): ByteArray =
        ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(number).array()

    private fun ByteArray.fit(size: Int): ByteArray =
        ByteArray(size) { if (it < this.size) this[it] else 0x36 }

    private companion object {
        const val PIECE = 4096
    }
}

/** The parts of a compound file, the container that Excel puts a locked workbook in (MS-CFB). */
private class CompoundFile(bytes: ByteArray) {
    private val file = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
    private val sectorSize = 1 shl file.getShort(30).toInt()

    /** The sector that follows each sector. */
    private val next: IntArray
    private val nextSmall: IntArray
    private val directory: ByteBuffer

    /** Holds every stream that is too short for sectors of its own. */
    private val small: ByteArray
    private val smallBelow = file.getInt(56)

    init {
        if (file.getLong(0) != -0x1ee54e5e1fee3030L || sectorSize !in setOf(512, 4096)) {
            throw CannotUnlock()
        }
        val places = (0 until 109).map { file.getInt(76 + 4 * it) }.toMutableList()
        var more = file.getInt(68)
        while (more >= 0 && places.size * sectorSize <= bytes.size + 109 * sectorSize) {
            val at = (more + 1) * sectorSize
            for (i in 0 until sectorSize / 4 - 1) places += file.getInt(at + 4 * i)
            more = file.getInt(at + sectorSize - 4)
        }
        next = numbers(places.filter { it >= 0 }.map(::sector))
        directory = ByteBuffer.wrap(chain(file.getInt(48))).order(ByteOrder.LITTLE_ENDIAN)
        nextSmall = numbers(listOf(chain(file.getInt(60))))
        small = chain(directory.getInt(116))
    }

    private fun sector(number: Int): ByteArray {
        val from = (number + 1) * sectorSize
        return file.array().copyOfRange(from, from + sectorSize)
    }

    private fun numbers(sectors: List<ByteArray>): IntArray = sectors.flatMap { sector ->
        val all = ByteBuffer.wrap(sector).order(ByteOrder.LITTLE_ENDIAN)
        List(sector.size / 4) { all.getInt(4 * it) }
    }.toIntArray()

    /** The numbers of the sectors after [first]. One that comes round again would never end. */
    private fun follow(first: Int, next: IntArray): List<Int> {
        val passed = LinkedHashSet<Int>()
        var at = first
        while (at >= 0) {
            if (!passed.add(at)) throw CannotUnlock()
            at = next[at]
        }
        return passed.toList()
    }

    private fun chain(first: Int): ByteArray = join(follow(first, next).map(::sector))

    private fun join(parts: List<ByteArray>): ByteArray {
        val all = ByteBuffer.allocate(parts.sumOf { it.size })
        parts.forEach(all::put)
        return all.array()
    }

    fun stream(name: String): ByteArray {
        for (at in 0 until directory.capacity() step 128) {
            val length = directory.getShort(at + 64) / 2 - 1
            if (length != name.length || name.indices.any { directory.getChar(at + 2 * it) != name[it] }) {
                continue
            }
            val first = directory.getInt(at + 116)
            val size = directory.getInt(at + 120)
            val whole = if (size >= smallBelow) chain(first) else {
                join(follow(first, nextSmall).map { small.copyOfRange(it * 64, it * 64 + 64) })
            }
            if (size !in 0..whole.size) throw CannotUnlock()
            return whole.copyOf(size)
        }
        throw CannotUnlock()
    }
}
