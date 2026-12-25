package io.github.priyanshuiron.paisapilot.capture

import java.security.MessageDigest
import java.util.UUID

/**
 * Gives each notification a random ID that it keeps until it is cleared, through updates and
 * restarts. If its key is used again after that, the ID is a new one.
 *
 * The post time isn't used, because every update changes it. Only a hash of the key is kept, since
 * an app can put payment details in the key.
 */
class NotificationIds(private val store: Store) {
    fun idFor(key: String): String {
        val name = nameOf(key)
        return store.read(name) ?: UUID.randomUUID().toString().also { store.write(name, it) }
    }

    fun cleared(key: String) = store.write(nameOf(key), null)

    /** Forgets notifications that were cleared while nothing was listening. */
    fun keepOnly(showing: Collection<String>) {
        val kept = showing.map(::nameOf).toSet()
        store.names()
            .filter { it.startsWith(PREFIX) && it !in kept }
            .forEach { store.write(it, null) }
    }

    private fun nameOf(key: String): String {
        val hash = MessageDigest.getInstance("SHA-256").digest(key.toByteArray())
        return PREFIX + hash.joinToString("") { "%02x".format(it) }
    }

    private companion object {
        const val PREFIX = "id:"
    }
}
