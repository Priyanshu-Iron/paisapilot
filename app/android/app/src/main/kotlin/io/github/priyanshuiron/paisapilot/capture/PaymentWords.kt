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
    val line = text.replace(spaces, " ")
    val offers = if (coaxing.containsMatchIn(line)) line else line.replace(cashback, " ")
    if (promotion.containsMatchIn(offers) && !moneyLeft.containsMatchIn(text)) return false
    val clean = line.replace(reward, " ").replace(balance, " ").replace(address, " ").replace(account, " ")
    return anyAmount.containsMatchIn(clean) &&
        (outcome.containsMatchIn(clean) || hindiPayment.containsMatchIn(clean) || isNamed(clean))
}

/** "Transfer of ₹500", with no verb. An advert says "transfer" too, but about money that could move. */
private fun isNamed(text: String) =
    paymentWord.containsMatchIn(text) && (taken.containsMatchIn(text) || reference.containsMatchIn(text)) ||
        described.containsMatchIn(text) && !invitation.containsMatchIn(text)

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

/** Cashback that has reached the account is money in, and no longer an offer. */
private val cashback = words(
    """\bcashback(?= (?:of (?:₹|rs\.?|inr)\s*[\d,.]+ )?(?:(?:has been|is|was) )?(?:credited|received) (?:to|in|into) """ +
        """(?:your )?(?:bank )?(?:a/c|ac|acct|account)\b)""",
)
private val coaxing = words(
    """\b(?:get|earn|win|enjoy|grab|avail|up ?to|when|if|once|after|within|every|next|soon)\b""" +
        """|\bt ?& ?cs?\b""",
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

/** Money moved, or the alert says how that ended. */
private val outcome = words(
    """\b(?:reversal|reversed|refund|refunded|paid|debited|sent|received|credited|transferred""" +
        """|repaid|returned|spent|added|successful|completed|failed|declined|unsuccessful""" +
        """|cancelled|canceled|rejected|pending|processing)\b""",
)
private val paymentWord = words("""\b(?:upi|payment|transaction|transfer|repayment|purchase)\b""")
private val reference = words(
    """\b(?:utr|ref(?:erence)?|(?:transaction|txn)\s+id)\b\.?\s*""" +
        """(?:(?:no|number|id)\b\.?)?\s*[:#-]?\s*\d{6,20}\b""",
)
private val taken = words("""\b(?:deducted|withdrawn|charged|executed|processed|settled)\b""")
private const val AMOUNT = """(?:₹|\brs\.?|\binr)\s*\d[\d,.]*"""
private const val NAMED = """(?:payment|transaction|transfer|repayment|purchase)\b"""
private val described = words(
    """\b(?:(?:payment|transaction|repayment|purchase)(?: of| for)?|transfer of) $AMOUNT""" +
        """|$AMOUNT (?:\w+ )?$NAMED""",
)

private const val GIFT =
    """(?:e-?)?(?:gift )?(?:vouchers?|gift cards?|rewards?(?: points?)?|scratch cards?)\b"""
private const val KIND =
    """(?:(?!(?:from|by|for|to|towards|at|on|and|via|cash)\b)[\p{L}&-]+ ){0,3}"""
private const val NOT_BANKED = """(?![^.!?]{0,30}\b(?:to|in|into) (?:your )?""" +
    """(?:bank (?:a/c|account)|(?:a/c|ac|acct|account) (?:no\.? ?)?[x*]+\d))"""

/** A voucher or reward that someone got. It isn't money, unless it went to a bank account. */
private val reward = words(
    """\b(?:received|won|earned|got) (?:(?:an?|your|the) )?(?:$AMOUNT )?$KIND$GIFT""" +
        """(?: (?:of|worth) $AMOUNT)?$NOT_BANKED""" +
        """|(?:$AMOUNT $KIND$GIFT|\b$GIFT (?:of|worth) $AMOUNT) (?:(?:has|have) been |is |was )?""" +
        """(?:credited|added|sent|received|issued|activated|unlocked)\b$NOT_BANKED""",
)
private val invitation = words(
    """\b(?:make|do|complete|every|each|next|first|earn|win|awaits?|unlock|claim)\b|\bt ?& ?cs?\b""",
)
private val hindiRefusal = hindi(
    "ओटीपी|पासवर्ड|कैशबैक|ऑफ\u093C?र|छूट|अनुरोध|देय|निर्धारित|होगा|होगी|होंगे|जाएगा|जाएगी|जाएंगे|जाएँगे",
)
private val hindiPayment = hindi(
    "भुगतान|पेमेंट|लेन-?देन|ट्रांजैक्शन|डेबिट|क्रेडिट|जमा|प्राप्त|मिले|भेजे|भेजा|दिए|कटे|कट गए|कट गया" +
        "|काटे|काटा|चुकाए|ट्रांसफ\u093C?र|रिफ\u093C?ंड",
)
