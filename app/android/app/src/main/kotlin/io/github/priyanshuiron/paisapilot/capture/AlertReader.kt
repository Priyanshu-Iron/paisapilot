package io.github.priyanshuiron.paisapilot.capture

/** One notification as Android posted it. */
interface Posted {
    val source: String
    val postedAtMs: Long
    val key: String
    val isGroupSummary: Boolean

    fun title(): String

    fun body(): String

    fun expanded(): String = ""
}

/**
 * What the ledger gets to see of one notification. Lives in memory only. This isn't a data class,
 * so printing one never shows its text.
 */
class Alert(
    val id: String,
    val source: String,
    val title: String,
    val body: String,
    val postedAtMs: Long,
    val expanded: String = "",
)

/** Reads a notification only after its app and post time have been accepted. */
class AlertReader(private val filter: SourceFilter, private val ids: NotificationIds) {
    fun read(posted: Posted): Alert? {
        if (!filter.accepts(posted.source, posted.postedAtMs) || posted.isGroupSummary) return null
        val title = posted.title()
        val body = posted.body().takeUnless { it == title }.orEmpty()
        val expanded = posted.expanded().takeUnless { it == title || it == body }.orEmpty()
        val text = listOf(title, body, expanded).filter { it.isNotEmpty() }.joinToString(" ")
        if (text.length > 600 || password.containsMatchIn(text) || !currency.containsMatchIn(text)) {
            return null
        }
        return Alert(
            ids.idFor(posted.key), posted.source, title, body, posted.postedAtMs, expanded,
        )
    }

    private companion object {
        val currency = Regex("""₹|\b(?:rs|inr)(?=\W|\d)|rupees?|रु""", RegexOption.IGNORE_CASE)
        val password = Regex(
            """\b(otp|one[- ]time|password|cvv|verification code|security code|passcode)\b|ओटीपी|पासवर्ड""",
            RegexOption.IGNORE_CASE,
        )
    }
}
