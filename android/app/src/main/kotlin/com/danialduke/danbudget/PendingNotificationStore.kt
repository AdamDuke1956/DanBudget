package com.danialduke.danbudget

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.abs

object PendingNotificationStore {
    val ALLOWED_PACKAGES = setOf(
        "com.maybank2u.life",
        "com.maybank2u.m2umobile",
        "com.bankislam.bimbmobile",
        "com.bankislam.go",
        "my.com.bankislam.bimbmobile",
        "my.com.tngdigital.ewallet",
        "com.cimbmalaysia.octo",
        "my.com.cimb.cimbclicks",
        "my.com.gxbank.app",
        "com.grabtaxi.passenger",
        "com.shopee.my",
        "my.com.myboost",
        "my.com.boostbank.app",
        "com.bigpayme.mobile",
        "com.rhbgroup.rhbmobilebanking",
        "my.com.hongleong.hlbconnect",
        "com.publicbank.pbengage",
        "my.com.bankrakyat.irakyat",
        "my.com.aeonbank.mobile",
        "com.transferwise.android",
        "com.paypal.android.p2pmobile"
    )

    private const val QUEUE = "queue"
    private const val IN_FLIGHT = "in_flight"
    private const val SEEN = "recent_posts"
    private const val ENABLED_SINCE = "enabled_since"
    private val whitespace = Regex("\\s+")

    private fun prefs(context: Context) =
        context.getSharedPreferences("danbudget_captured_notifications", Context.MODE_PRIVATE)

    private fun normalize(title: String, text: String) =
        "$title $text".trim().lowercase().replace(whitespace, " ")

    @Synchronized
    fun isCaptureEnabled(context: Context) = prefs(context).getBoolean("capture_enabled", false)

    @Synchronized
    fun setCaptureEnabled(context: Context, enabled: Boolean): Boolean {
        val editor = prefs(context).edit().putBoolean("capture_enabled", enabled)
        if (enabled && !isCaptureEnabled(context)) {
            editor.putLong(ENABLED_SINCE, System.currentTimeMillis())
        }
        return editor.commit()
    }

    // Existing installations that already opted in have no start timestamp.
    fun enabledSince(context: Context) = prefs(context).getLong(ENABLED_SINCE, 0L)

    @Synchronized
    fun enqueue(
        context: Context,
        packageName: String,
        title: String,
        text: String,
        timestampMs: Long,
        sample: Boolean = false
    ): Boolean {
        if (packageName !in ALLOWED_PACKAGES || (title.isBlank() && text.isBlank())) return false
        val storage = prefs(context)
        val normalized = normalize(title, text)
        // Reconnecting replays active posts, including already reviewed reload
        // pairs. Remember the post fingerprints independently of the queue.
        val fingerprint = "$timestampMs:$packageName:${normalized.hashCode()}"
        val seen = storage.getStringSet(SEEN, emptySet()).orEmpty()
        if (!sample && (!isCaptureEnabled(context) || fingerprint in seen)) return false
        val queue = JSONArray(storage.getString(QUEUE, "[]"))
        for (index in 0 until queue.length()) {
            val item = queue.getJSONObject(index)
            if (item.getString("id").startsWith("sample:") == sample &&
                item.getString("packageName") == packageName &&
                abs(timestampMs - item.getLong("timestampMs")) <= 60_000L &&
                normalize(item.getString("title"), item.getString("text")) == normalized
            ) return false
        }
        queue.put(JSONObject().apply {
            val id = "$packageName:$timestampMs:${text.hashCode()}"
            put("id", if (sample) "sample:$id" else id)
            put("packageName", packageName)
            put("title", title)
            put("text", text)
            put("timestampMs", timestampMs)
        })
        while (queue.length() > 200) queue.remove(0)
        val editor = storage.edit().putString(QUEUE, queue.toString())
        if (!sample) {
            editor.putStringSet(SEEN, (seen + fingerprint).sortedDescending().take(200).toSet())
        }
        return editor.commit()
    }

    @Synchronized
    fun count(context: Context): Int = JSONArray(prefs(context).getString(QUEUE, "[]")).length()

    @Synchronized
    fun drainAll(context: Context): List<Map<String, Any>> {
        val storage = prefs(context)
        // Retain a replay copy until the SQLite transaction commits.
        val batch = JSONArray(storage.getString(IN_FLIGHT, "[]"))
        val queue = JSONArray(storage.getString(QUEUE, "[]"))
        for (index in 0 until queue.length()) batch.put(queue.getJSONObject(index))
        while (batch.length() > 200) batch.remove(0)
        val records = List(batch.length()) { index ->
            val item = batch.getJSONObject(index)
            mapOf<String, Any>(
                "id" to item.getString("id"),
                "packageName" to item.getString("packageName"),
                "title" to item.getString("title"),
                "text" to item.getString("text"),
                "timestampMs" to item.getLong("timestampMs")
            )
        }
        if (queue.length() > 0) {
            check(storage.edit().remove(QUEUE).putString(IN_FLIGHT, batch.toString()).commit())
        }
        return records
    }

    @Synchronized
    fun acknowledge(context: Context) = prefs(context).edit().remove(IN_FLIGHT).commit()
}
