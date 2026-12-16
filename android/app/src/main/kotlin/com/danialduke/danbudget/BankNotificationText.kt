package com.danialduke.danbudget

internal object BankNotificationText {
    private val currency = Regex("""\b(?:RM|MYR)\s*\d""", RegexOption.IGNORE_CASE)
    private val authentication = Regex(
        """\b(?:otp|tac|verification code|one[- ]time password|secure2u approval|approve|approval required)\b""",
        RegexOption.IGNORE_CASE
    )
    private val invisible = Regex("""[\u200b-\u200f\u2060\ufeff]""")
    private val spaces = Regex("""[\s\p{Zs}]+""")

    private fun clean(value: String) =
        value.replace(invisible, "").replace(spaces, " ").trim()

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
        if (authentication.containsMatchIn(message) || !currency.containsMatchIn(message)) return null

        // Never merge multiple inbox transactions into a single payment.
        if (lines.count { currency.containsMatchIn(clean(it)) } > 1) return null
        val body = parts.filterNot { part ->
            heading.contains(part) || parts.any { other -> other != part && other.contains(part) }
        }.joinToString("\n")
        return heading to body
    }
}
