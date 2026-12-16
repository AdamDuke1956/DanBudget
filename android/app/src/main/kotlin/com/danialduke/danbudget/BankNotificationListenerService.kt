package com.danialduke.danbudget

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class BankNotificationListenerService : NotificationListenerService() {
    companion object {
        @Volatile var connected = false
            private set
        @Volatile var onChange: (() -> Unit)? = null

        fun hasAccess(context: Context): Boolean {
            val enabled = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
            val listener = ComponentName(context, BankNotificationListenerService::class.java)
            return enabled.orEmpty().split(':').any { ComponentName.unflattenFromString(it) == listener }
        }

        fun reconnectIfNeeded(context: Context) {
            if (!connected && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                PendingNotificationStore.isCaptureEnabled(context)
            ) {
                // Access may have been revoked between the status check and this call.
                runCatching {
                    if (hasAccess(context)) {
                        requestRebind(ComponentName(context, BankNotificationListenerService::class.java))
                    }
                }
            }
        }
    }

    override fun onListenerConnected() {
        connected = true
        if (PendingNotificationStore.isCaptureEnabled(applicationContext)) {
            // Android can only return notifications that are still active.
            val since = PendingNotificationStore.enabledSince(applicationContext)
            val active = runCatching { activeNotifications }.getOrNull()
            active.orEmpty().filter { it.postTime >= since }.sortedBy { it.postTime }
                .forEach { capture(it) }
        }
        onChange?.invoke()
    }

    override fun onListenerDisconnected() {
        connected = false
        onChange?.invoke()
        reconnectIfNeeded(applicationContext)
    }

    override fun onDestroy() {
        if (connected) {
            connected = false
            onChange?.invoke()
        }
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn != null && PendingNotificationStore.isCaptureEnabled(applicationContext) &&
            capture(sbn)
        ) onChange?.invoke()
    }

    private fun capture(sbn: StatusBarNotification): Boolean {
        if (sbn.packageName !in PendingNotificationStore.ALLOWED_PACKAGES || sbn.isOngoing) return false
        if ((sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return false
        val extras = sbn.notification.extras ?: return false
        fun field(key: String) = extras.getCharSequence(key)?.toString().orEmpty()
        val content = BankNotificationText.extract(
            field(Notification.EXTRA_TITLE),
            field(Notification.EXTRA_TITLE_BIG),
            field(Notification.EXTRA_BIG_TEXT),
            field(Notification.EXTRA_TEXT),
            extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES).orEmpty().map { it.toString() },
            field(Notification.EXTRA_SUB_TEXT)
        ) ?: return false
        return PendingNotificationStore.enqueue(
            applicationContext, sbn.packageName, content.first, content.second, sbn.postTime
        )
    }
}
