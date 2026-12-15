package com.danialduke.danbudget

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class BankNotificationListenerService : NotificationListenerService() {
    private val currency = Regex("""\b(?:RM|MYR)\s*\d""", RegexOption.IGNORE_CASE)
    private val authentication = Regex(
        """\b(?:otp|tac|verification code|one-time password|secure2u approval|approve transaction)\b""",
        RegexOption.IGNORE_CASE
    )

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null || !PendingNotificationStore.isCaptureEnabled(applicationContext)) return
        if (sbn.packageName !in PendingNotificationStore.ALLOWED_PACKAGES || sbn.isOngoing) return
        if ((sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val extras = sbn.notification.extras ?: return
        fun field(key: String) = extras.getCharSequence(key)?.toString().orEmpty().trim()
        val title = field(Notification.EXTRA_TITLE)
        val body = field(Notification.EXTRA_BIG_TEXT).ifBlank { field(Notification.EXTRA_TEXT) }
        val subText = field(Notification.EXTRA_SUB_TEXT)
        val combinedText = if (subText.isEmpty() || subText == title || body.contains(subText)) {
            body
        } else {
            "$body\n$subText".trim()
        }
        val message = "$title $combinedText"
        if (!currency.containsMatchIn(message) || authentication.containsMatchIn(message)) return
        PendingNotificationStore.enqueue(applicationContext, sbn.packageName, title, combinedText, sbn.postTime)
    }
}
