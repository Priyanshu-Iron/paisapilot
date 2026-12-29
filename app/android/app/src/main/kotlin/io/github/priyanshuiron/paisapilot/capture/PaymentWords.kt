package io.github.priyanshuiron.paisapilot.capture

/**
 * Whether losing this alert could lose a payment. It only decides what [AlertQueue] counts, and
 * never what is delivered or recorded, so when in doubt the answer is yes.
 *
 * `AlertParser` in Dart does the real reading. These are its rules for telling a payment from a
 * password, request, advert or balance, and `shared/golden/alert_kinds.tsv` keeps the two in step.
 */
internal fun mayBePayment(text: String): Boolean {
    if (refused.containsMatchIn(text.replace(ifNotYou, " ")) || hindiRefusal.containsMatchIn(text)) {
        return false
    }
    if (promotion.containsMatchIn(text) && !moneyLeft.containsMatchIn(text)) return false
    val clean = text.replace(spaces, " ").replace(balance, " ").replace(address, " ").replace(account, " ")
    return anyAmount.containsMatchIn(clean) &&
        (paymentWord.containsMatchIn(clean) || hindiPayment.containsMatchIn(clean))
}

private fun words(pattern: String) = Regex(pattern, RegexOption.IGNORE_CASE)

/** Whole Hindi words. `\b` treats Hindi letters differently on Android and in tests. */
private fun hindi(pattern: String) = words("(?:^|[^\\p{L}\\p{M}])(?:$pattern)(?![\\p{L}\\p{M}])")

private val spaces = Regex("""\s+""")

private val refused = words(
    """\b(otp|one[- ]time|password|cvv|requested|requests?|collect|will be|to be|due|scheduled""" +
        """|fraud(?:ulent)?|scam|suspicious|unauthori[sz]ed|tap to pay|pay now|reminder""" +
        """|upcoming|verification code|security code|passcode|requesting)\b""",
)

private val promotion = words(
    """\b(cashback|offer|discount|coupon|mandate|apply now|pre-?approved|eligible|instant loan""" +
        """|invest now|open now|limited period|can be credited|and win|stand a chance""" +
        """|credited (?:to your (?:bank )?account )?(?:instantly|in (?:minutes|seconds)|within))\b""" +
        """|\bup ?to (?:₹|rs\.?|inr)|(?:₹|\brs\.?|\binr)\s*[\d,.]+ off\b""",
)

/** What a bank adds after a real debit, such as "Not you? Report fraud". */
private val ifNotYou = words(
    """\b(?:if (?:this |it )?(?:was |is )?not|if (?:this |it )?(?:wasn|isn)['’]t|not) """ +
        """(?:(?:done|made|initiated|authori[sz]ed) by )?you\b(?:(?!₹|\brs\b|\binr\b).)*""",
)
private val moneyLeft = words("""\b(paid|debited|sent)\b""")
private val balance = words(
    """\b(?:avl|avbl|available)?\s*(?:bal(?:ance)?|limit|lmt)\b[^₹\d]*(?:₹|rs\.?|inr)\s*[\d,.]+""",
)
private val address = Regex("""\S+@\S+""")
private val account =
    words("""(?:\byour\s+)?\b(?:a/c|ac|acct|account)\b\.?\s*(?:no\.?)?\s*[x*]*\d*""")
private val anyAmount = words(
    """(?:₹|\brs\.?|\binr|रु(?:पये|पए)?\.?)\s*[\d०-९]|[\d०-९]\s*(?:rupees?\b|rs\b|रु)""",
)

/** Every word that lets the Dart rules read a payment, or say that they couldn't. */
private val paymentWord = words(
    """\b(?:upi|payment|transaction|transfer|repayment|purchase|reversal|reversed|refund|refunded""" +
        """|paid|debited|sent|received|credited|transferred|repaid|returned|spent|added|successful""" +
        """|completed|failed|declined|unsuccessful|cancelled|canceled|rejected|pending|processing)\b""",
)
private val hindiRefusal = hindi(
    "ओटीपी|पासवर्ड|कैशबैक|ऑफ\u093C?र|छूट|अनुरोध|देय|निर्धारित|होगा|होगी|होंगे|जाएगा|जाएगी|जाएंगे|जाएँगे",
)
private val hindiPayment = hindi(
    "भुगतान|पेमेंट|लेन-?देन|ट्रांजैक्शन|डेबिट|क्रेडिट|जमा|प्राप्त|मिले|भेजे|भेजा|दिए|कटे|कट गए|कट गया" +
        "|काटे|काटा|चुकाए|ट्रांसफ\u093C?र|रिफ\u093C?ंड",
)
