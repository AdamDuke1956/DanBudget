package com.danialduke.danbudget

internal object BankNotificationText {
    private const val SAFE_CODES =
        "RM|MYR|USD|SGD|EUR|GBP|JPY|AUD|THB|IDR|CNY|RMB|KRW|HKD|TWD|NTD|" +
            "VND|PHP|INR|CAD|CHF|NZD|AED|SAR|BND|QAR|KWD|BHD|OMR|SEK|NOK|DKK|" +
            "PLN|ZAR|BRL|MXN|CZK|HUF|ILS|PKR|BDT|LKR|MMK|KHR|LAK|NPR|EGP|NGN|" +
            "KES|ARS|CLP|COP|RUB|UAH"

    private val codeAmount = Regex(
        """(?:\b(?:$SAFE_CODES)\s*\d|\bRp\.?\s*\d|\d(?:\.\d{1,2})?\s+(?:$SAFE_CODES)\b)""",
        RegexOption.IGNORE_CASE
    )
    private val upperCodeAmount = Regex("""(?:\bTRY\s*\d|\d(?:\.\d{1,2})?\s+TRY\b)""")
    private val symbolAmount = Regex(
        """(?:(?:US|USD|S|SG|A|AU|C|CA|HK|NT|NZ|B|BN)\$|(?:CN|JP)¥|(?<![A-Za-z])\$|[€£¥￥₩฿₹₱₫])\s*\d"""
    )
    private val authentication = Regex(
        """\b(?:otp|tac|verification code|one[- ]time password|secure2u approval|approve|approval required)\b""",
        RegexOption.IGNORE_CASE
    )
    private val invisible = Regex("""[\u200b-\u200f\u2060\ufeff]""")
    private val spaces = Regex("""[\s\p{Zs}]+""")

    private fun clean(value: String) =
        value.replace(invisible, "").replace(spaces, " ").trim()

    private fun hasCurrency(value: String) =
        codeAmount.containsMatchIn(value) ||
            upperCodeAmount.containsMatchIn(value) ||
            symbolAmount.containsMatchIn(value)

    fun extract(
        title: String, bigTitle: String, bigText: String, text: String,
        lines: List<String>, subText: String
    ): Pair<String, String>? {
        // The compact view can contain the amount while the expanded view
        // names the transaction (or vice versa). Check both for approvals.
        val heading = clean(title).ifEmpty { clean(bigTitle) }
        val parts = (listOf(bigTitle, bigText, text) + lines + subText)
            .map(::clean).filter { it.isNotEmpty() }.distinct()
        val message = (listOf(heading) + parts).joinToString(" ")
        if (authentication.containsMatchIn(message) || !hasCurrency(message)) return null

        // Never merge multiple inbox transactions into a single payment.
        if (lines.count { hasCurrency(clean(it)) } > 1) return null
        val body = parts.filterNot { part ->
            heading.contains(part) || parts.any { other -> other != part && other.contains(part) }
        }.joinToString("\n")
        return heading to body
    }
}
