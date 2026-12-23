package com.danialduke.danbudget

import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.media.AudioAttributes
import android.media.SoundPool
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.provider.Settings
import android.provider.MediaStore
import android.provider.OpenableColumns
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.File
import java.io.FileOutputStream
import java.io.InputStreamReader
import java.nio.charset.StandardCharsets

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL = "com.danialduke.danbudget/backup_file"
        private const val SFX_CHANNEL = "com.danialduke.danbudget/sfx"
        private const val REQ_CREATE_DOCUMENT = 9101
        private const val REQ_OPEN_DOCUMENT = 9102
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null
    private var pendingFileName: String? = null
    private val captureChanged: () -> Unit = {
        runOnUiThread { captureChannel?.invokeMethod("captureChanged", null) }
    }
    private var captureChannel: MethodChannel? = null
    private var sfxChannel: MethodChannel? = null
    private var soundPool: SoundPool? = null
    private val soundIds = mutableMapOf<String, Int>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        captureChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.danialduke.danbudget/notification_capture"
        ).also { it.setMethodCallHandler(::handleCapture) }
        sfxChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SFX_CHANNEL
        ).also { it.setMethodCallHandler(::handleSfx) }
        BankNotificationListenerService.onChange = captureChanged
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "saveToDownloadsFolder" -> {
                    val fileName = call.argument<String>("fileName") ?: "danbudget-backup.json"
                    val content = call.argument<String>("content") ?: ""
                    val subfolder = call.argument<String>("subfolder") ?: "DanBudget"
                    handleSaveToDownloads(fileName, content, subfolder, result)
                }
                "saveWithPicker" -> {
                    val fileName = call.argument<String>("fileName") ?: "danbudget-backup.json"
                    val content = call.argument<String>("content") ?: ""
                    launchCreateDocumentPicker(fileName, content, result)
                }
                "pickJsonFile" -> {
                    launchOpenDocumentPicker(result)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (BankNotificationListenerService.onChange === captureChanged) {
            BankNotificationListenerService.onChange = null
        }
        captureChannel?.setMethodCallHandler(null)
        captureChannel = null
        sfxChannel?.setMethodCallHandler(null)
        sfxChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        soundPool?.release()
        soundPool = null
        soundIds.clear()
        super.onDestroy()
    }

    private fun ensureSoundPool(): SoundPool {
        soundPool?.let { return it }
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        return SoundPool.Builder()
            .setMaxStreams(4)
            .setAudioAttributes(attrs)
            .build()
            .also { soundPool = it }
    }

    private fun handleSfx(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> {
                val assetPaths = call.argument<List<*>>("assets")?.filterIsInstance<String>().orEmpty()
                val pool = ensureSoundPool()
                val loader = FlutterInjector.instance().flutterLoader()
                for (asset in assetPaths) {
                    if (soundIds.containsKey(asset)) continue
                    val key = loader.getLookupKeyForAsset(asset)
                    try {
                        assets.openFd(key).use { afd ->
                            val id = pool.load(afd, 1)
                            if (id != 0) soundIds[asset] = id
                        }
                    } catch (_: Exception) {
                        try {
                            val safeName = asset.replace('/', '_')
                            val outFile = File(cacheDir, "sfx_$safeName")
                            assets.open(key).use { input ->
                                FileOutputStream(outFile).use { output ->
                                    input.copyTo(output)
                                }
                            }
                            val id = pool.load(outFile.absolutePath, 1)
                            if (id != 0) soundIds[asset] = id
                        } catch (_: Exception) {
                        }
                    }
                }
                result.success(true)
            }
            "play" -> {
                val asset = call.argument<String>("asset")
                val volume = (call.argument<Number>("volume")?.toFloat() ?: 0.5f).coerceIn(0f, 1f)
                val pool = soundPool
                val soundId = if (asset != null) soundIds[asset] else null
                if (pool != null && soundId != null) {
                    pool.play(soundId, volume, volume, 1, 0, 1.0f)
                }
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    override fun onResume() {
        super.onResume()
        BankNotificationListenerService.reconnectIfNeeded(applicationContext)
    }

    private fun openSettings(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }

    private fun handleCapture(call: MethodCall, result: MethodChannel.Result) {
        val store = PendingNotificationStore
        val context = applicationContext
        try {
            val value: Any = when (call.method) {
                "isListenerConnected" -> BankNotificationListenerService.connected
                "isListenerPermissionGranted" -> BankNotificationListenerService.hasAccess(context)
                "openListenerSettings" -> openSettings(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                "isBatteryOptimizationIgnored" ->
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                        (getSystemService(POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(packageName)
                "openBatteryOptimizationSettings" ->
                    openSettings(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) ||
                        openSettings(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                "isCaptureEnabled" -> store.isCaptureEnabled(context)
                "setCaptureEnabled" -> store.setCaptureEnabled(context, call.argument<Boolean>("enabled") == true)
                    .also { if (it) BankNotificationListenerService.reconnectIfNeeded(context) }
                "drainCapturedNotifications" -> store.drainAll(context)
                "acknowledgeCapturedNotifications" -> store.acknowledge(context)
                "getCapturedCount" -> store.count(context)
                "injectSampleNotification" -> store.enqueue(
                    context,
                    call.argument<String>("packageName").orEmpty(),
                    call.argument<String>("title").orEmpty(),
                    call.argument<String>("text").orEmpty(),
                    call.argument<Number>("timestampMs")?.toLong() ?: System.currentTimeMillis(),
                    sample = true
                )
                else -> return result.notImplemented()
            }
            result.success(value)
        } catch (_: Exception) {
            result.error("CAPTURE_FAILED", "Unable to access notification capture", null)
        }
    }

    private fun handleSaveToDownloads(
        fileName: String,
        content: String,
        subfolder: String,
        result: MethodChannel.Result
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            var insertedUri: Uri? = null
            try {
                val relativePath = if (subfolder.isNotBlank()) {
                    "${Environment.DIRECTORY_DOWNLOADS}/$subfolder"
                } else {
                    Environment.DIRECTORY_DOWNLOADS
                }
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                    put(MediaStore.MediaColumns.MIME_TYPE, "application/json")
                    put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val resolver = applicationContext.contentResolver
                val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: throw IllegalStateException("Could not create file in Downloads/$subfolder")
                insertedUri = uri

                resolver.openOutputStream(uri)?.use { out ->
                    out.write(content.toByteArray(StandardCharsets.UTF_8))
                    out.flush()
                } ?: throw IllegalStateException("Could not open output stream for backup file")

                val doneValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                resolver.update(uri, doneValues, null, null)

                val displayLocation = if (subfolder.isNotBlank()) {
                    "Downloads/$subfolder/$fileName"
                } else {
                    "Downloads/$fileName"
                }
                result.success(
                    mapOf(
                        "saved" to true,
                        "cancelled" to false,
                        "location" to displayLocation,
                        "uri" to uri.toString()
                    )
                )
            } catch (e: Exception) {
                insertedUri?.let { uri ->
                    try {
                        applicationContext.contentResolver.delete(uri, null, null)
                    } catch (_: Exception) {
                    }
                }
                result.error("SAVE_FAILED", e.message ?: "Failed to save backup file", null)
            }
        } else {
            // Android 6-9 (API 23-28): use Storage Access Framework so no storage permissions are needed.
            launchCreateDocumentPicker(fileName, content, result)
        }
    }

    private fun launchCreateDocumentPicker(
        fileName: String,
        content: String,
        result: MethodChannel.Result
    ) {
        if (pendingResult != null) {
            result.error("BUSY", "Another file operation is already in progress", null)
            return
        }
        pendingResult = result
        pendingSaveContent = content
        pendingFileName = fileName
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
            putExtra(Intent.EXTRA_TITLE, fileName)
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, REQ_CREATE_DOCUMENT)
    }

    private fun launchOpenDocumentPicker(result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("BUSY", "Another file operation is already in progress", null)
            return
        }
        pendingResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf("application/json", "text/plain", "application/octet-stream")
            )
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, REQ_OPEN_DOCUMENT)
    }

    @Deprecated("Required for FlutterFragmentActivity startActivityForResult compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQ_CREATE_DOCUMENT && requestCode != REQ_OPEN_DOCUMENT) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        val resultCallback = pendingResult
        val contentToWrite = pendingSaveContent
        val fallbackName = pendingFileName
        pendingResult = null
        pendingSaveContent = null
        pendingFileName = null

        if (resultCallback == null) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            if (requestCode == REQ_CREATE_DOCUMENT) {
                resultCallback.success(mapOf("saved" to false, "cancelled" to true))
            } else {
                resultCallback.success(mapOf("picked" to false, "cancelled" to true))
            }
            return
        }

        val uri = data.data!!
        if (requestCode == REQ_CREATE_DOCUMENT) {
            try {
                contentResolver.openOutputStream(uri)?.use { out ->
                    out.write((contentToWrite ?: "").toByteArray(StandardCharsets.UTF_8))
                    out.flush()
                } ?: throw IllegalStateException("Could not open destination file")

                val displayName = queryDisplayName(uri) ?: fallbackName ?: "danbudget-backup.json"
                resultCallback.success(
                    mapOf(
                        "saved" to true,
                        "cancelled" to false,
                        "location" to displayName,
                        "uri" to uri.toString()
                    )
                )
            } catch (e: Exception) {
                resultCallback.error("SAVE_FAILED", e.message ?: "Failed to write backup file", null)
            }
        } else {
            try {
                val content = contentResolver.openInputStream(uri)?.use { stream ->
                    BufferedReader(InputStreamReader(stream, StandardCharsets.UTF_8)).readText()
                } ?: throw IllegalStateException("Could not read selected file")
                val displayName = queryDisplayName(uri) ?: "backup.json"
                resultCallback.success(
                    mapOf(
                        "picked" to true,
                        "cancelled" to false,
                        "fileName" to displayName,
                        "content" to content
                    )
                )
            } catch (e: Exception) {
                resultCallback.error("READ_FAILED", e.message ?: "Failed to read selected file", null)
            }
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) cursor.getString(idx) else null
                } else {
                    null
                }
            }
        } catch (_: Exception) {
            null
        }
    }
}
