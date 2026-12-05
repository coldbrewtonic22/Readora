package com.readora.app

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.content.Intent
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.nfc.FormatException
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.Ndef
import android.os.Bundle
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : AudioServiceActivity() {
    private var ebookChannel: EbookChannel? = null
    private var storyChannel: StoryChannel? = null
    private var communityChannel: MethodChannel? = null
    private var pendingPostId: String? = null
    private var nfcChannel: MethodChannel? = null
    private var readingTimerChannel: MethodChannel? = null
    private var checkinChannel: MethodChannel? = null
    private var pendingCheckinOwner: String? = null
    private var pendingReadingFinish: String? = null
    private var pendingTagUri: String? = null
    private var resumed = false
    private var writerMode = false
    private val writer = NfcBookmarkWriter(
        this,
        onReaderMode = { enabled ->
            writerMode = enabled
            if (enabled) stopBookmarkReader() else startBookmarkReader()
        },
        onWriting = { nfcChannel?.invokeMethod("tagWriting", null) },
    )
    private var bookmarkReader: NfcAdapter.ReaderCallback? = null
    private val nfcAdapter by lazy { NfcAdapter.getDefaultAdapter(this) }

    override fun onCreate(savedInstanceState: Bundle?) {
        receiveCommunityIntent(intent)
        receiveNfcIntent(intent)
        receiveReadingIntent(intent)
        receiveCheckinIntent(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ebookChannel?.close()
        ebookChannel = EbookChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        storyChannel?.close()
        storyChannel = StoryChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        communityChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "readora/community")
            .apply {
                setMethodCallHandler { call, result ->
                    if (call.method == "takePost") {
                        result.success(pendingPostId)
                        pendingPostId = null
                    } else result.notImplemented()
                }
                if (pendingPostId != null) invokeMethod("postAvailable", null)
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "readora/family-alarms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "owner" -> {
                        FamilyAlarmReceiver.setOwner(this, call.arguments as? String)
                        result.success(null)
                    }
                    "apply" -> {
                        val owner = call.argument<String>("owner")
                        val items = call.argument<List<Map<String, Any?>>>("items")
                        if (owner == null || items == null) result.error("family_alarm", null, null)
                        else result.success(FamilyAlarmReceiver.apply(this, owner, items))
                    }
                    "settings" -> {
                        val intent = if (!FamilyAlarmReceiver.notificationsAllowed(this)) {
                            Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                        } else if (Build.VERSION.SDK_INT >= 31 && !FamilyAlarmReceiver.exactAllowed(this)) {
                            Intent(android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:$packageName"))
                        } else Intent(android.provider.Settings.ACTION_SETTINGS)
                        startActivity(intent)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "readora/notifications")
            .setMethodCallHandler { call, result ->
                if (call.method == "requestPermission") {
                    requestNotificationPermissionOnce()
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        checkinChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "readora/checkin_reminder")
            .apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "configure" -> {
                            CheckinReminderReceiver.configure(this@MainActivity,
                                call.argument<String>("owner"), call.argument<String>("qualifiedDay"))
                            result.success(null)
                        }
                        "requestPermission" -> {
                            if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 17028)
                            }
                            result.success(null)
                        }
                        "takeOpen" -> {
                            val owner = pendingCheckinOwner
                            pendingCheckinOwner = null
                            result.success(owner)
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        readingTimerChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "readora/reading_timer")
            .apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "stop" -> result.success(stopService(Intent(this@MainActivity, ReadingTimerService::class.java)))
                        "takePendingFinish" -> {
                            val id = pendingReadingFinish
                            pendingReadingFinish = null
                            result.success(id)
                        }
                        "update" -> {
                            val id = call.argument<String>("sessionId")
                            if (id.isNullOrBlank() || (!resumed && !ReadingTimerService.running)) {
                                result.success(null)
                                return@setMethodCallHandler
                            }
                            try {
                                val serviceIntent = Intent(this@MainActivity, ReadingTimerService::class.java)
                                    .putExtra(ReadingTimerService.EXTRA_SESSION, id)
                                    .putExtra("bookTitle", call.argument<String>("bookTitle"))
                                    .putExtra("seconds", call.argument<Number>("seconds")?.toLong() ?: 0L)
                                    .putExtra("paused", call.argument<Boolean>("paused") ?: false)
                                startForegroundService(serviceIntent)
                                requestNotificationPermissionOnce()
                                result.success(null)
                            } catch (error: RuntimeException) {
                                result.error("reading_timer_unavailable", error.message, null)
                            }
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        ReadingTimerService.onToggle = { id -> readingTimerChannel?.invokeMethod("toggle", id) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "readora/share")
            .setMethodCallHandler { call, result ->
                if (call.method != "shareText") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val text = call.arguments as? String
                if (text.isNullOrBlank()) {
                    result.error("empty_text", "No text to share", null)
                    return@setMethodCallHandler
                }
                val share = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                try {
                    startActivity(Intent.createChooser(share, null))
                    result.success(null)
                } catch (error: android.content.ActivityNotFoundException) {
                    result.error("unavailable", error.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "readora/librivox_rss")
            .setMethodCallHandler { call, result ->
                val xml = call.arguments as? String
                if (call.method != "parse" || xml == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                Thread {
                    try {
                        val tracks = LibrivoxRss.parse(xml)
                        runOnUiThread { result.success(tracks) }
                    } catch (_: Exception) {
                        runOnUiThread { result.error("invalid_rss", "Invalid LibriVox feed", null) }
                    }
                }.start()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "readora/audio_metadata")
            .setMethodCallHandler { call, result ->
                if (call.method != "durationMs") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.arguments as? String
                if (path == null) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                Thread {
                    val reader = MediaMetadataRetriever()
                    val duration = try {
                        reader.setDataSource(path)
                        reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()
                    } catch (_: RuntimeException) {
                        null
                    } finally {
                        reader.release()
                    }
                    runOnUiThread { result.success(duration) }
                }.start()
            }
        nfcChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "readora/nfc_intent",
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "takePendingTag" -> {
                        val uri = pendingTagUri
                        pendingTagUri = null
                        result.success(uri)
                    }
                    "isAvailable" -> result.success(nfcAdapter?.isEnabled == true)
                    "writeTag" -> {
                        if (resumed) writer.start(call.argument<String>("tagId"), nfcAdapter, result)
                        else result.error("unavailable", null, null)
                    }
                    "cancelWrite" -> result.success(writer.cancel())
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        communityChannel?.setMethodCallHandler(null)
        communityChannel = null
        ReadingTimerService.onToggle = null
        stopService(Intent(this, ReadingTimerService::class.java))
        readingTimerChannel?.setMethodCallHandler(null)
        readingTimerChannel = null
        nfcChannel?.setMethodCallHandler(null)
        nfcChannel = null
        checkinChannel?.setMethodCallHandler(null)
        checkinChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receiveCommunityIntent(intent)
        if (!writerMode) receiveNfcIntent(intent)
        receiveReadingIntent(intent)
        receiveCheckinIntent(intent)
    }

    private fun receiveCommunityIntent(intent: Intent?) {
        val uri = intent?.data ?: return
        if (intent.action != Intent.ACTION_VIEW || uri.scheme != "readora" || uri.host != "post") return
        val id = uri.pathSegments.singleOrNull() ?: return
        if (!id.matches(Regex("[A-Za-z0-9]{20}"))) return
        pendingPostId = id
        communityChannel?.invokeMethod("postAvailable", null)
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        startBookmarkReader()
    }

    private fun startBookmarkReader() {
        if (!resumed || writerMode || bookmarkReader != null) return
        val adapter = nfcAdapter ?: return
        if (!adapter.isEnabled) return

        val reader = object : NfcAdapter.ReaderCallback {
            override fun onTagDiscovered(tag: Tag) {
                val uri = bookmarkUri(tag) ?: return
                runOnUiThread {
                    if (bookmarkReader === this && resumed && !writerMode) {
                        publishBookmark(uri)
                    }
                }
            }
        }
        bookmarkReader = reader
        try {
            adapter.enableReaderMode(
                this,
                reader,
                NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_NO_PLATFORM_SOUNDS,
                null,
            )
        } catch (error: RuntimeException) {
            bookmarkReader = null
            Log.w("ReadoraNfc", "Could not start the bookmark reader", error)
        }
    }

    private fun bookmarkUri(tag: Tag): Uri? {
        val ndef = Ndef.get(tag) ?: return null
        return try {
            val message = ndef.cachedNdefMessage ?: ndef.use {
                it.connect()
                it.ndefMessage
            }
            message?.records?.firstOrNull()?.toUri()
        } catch (_: IOException) {
            null
        } catch (_: FormatException) {
            null
        } catch (_: RuntimeException) {
            null
        }
    }

    override fun onPause() {
        resumed = false
        stopBookmarkReader()
        writer.cancel()
        super.onPause()
    }

    @Deprecated("Required for the document picker on Android 8 and 9")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (storyChannel?.onActivityResult(requestCode, resultCode, data) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        ebookChannel?.close()
        ebookChannel = null
        storyChannel?.close()
        storyChannel = null
        writer.close()
        super.onDestroy()
    }

    private fun stopBookmarkReader() {
        if (bookmarkReader == null) return
        bookmarkReader = null
        try {
            nfcAdapter?.disableReaderMode(this)
        } catch (error: RuntimeException) {
            Log.w("ReadoraNfc", "Could not stop the bookmark reader", error)
        }
    }

    private fun receiveCheckinIntent(intent: Intent?) {
        if (intent?.action != CheckinReminderReceiver.ACTION_OPEN) return
        pendingCheckinOwner = intent.getStringExtra(CheckinReminderReceiver.OWNER)
        checkinChannel?.invokeMethod("openAvailable", null)
    }

    private fun receiveReadingIntent(intent: Intent?) {
        if (intent?.action != ReadingTimerService.ACTION_FINISH) return
        val session = ReadingTimerService.sessionFrom(intent) ?: return
        pendingReadingFinish = session
        readingTimerChannel?.invokeMethod("finishAvailable", null)
    }

    private fun requestNotificationPermissionOnce() {
        if (Build.VERSION.SDK_INT < 33 || !resumed ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) return
        val preferences = getSharedPreferences("readora_notifications", MODE_PRIVATE)
        if (preferences.getBoolean("requested", false)) return
        preferences.edit().putBoolean("requested", true).apply()
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1682)
    }

    private fun receiveNfcIntent(intent: Intent?) {
        if (intent?.action != NfcAdapter.ACTION_NDEF_DISCOVERED) return
        intent.data?.let(::publishBookmark)
    }

    private fun publishBookmark(uri: Uri) {
        if (uri.scheme != "readora" || uri.host != "tag") return
        pendingTagUri = uri.toString()
        nfcChannel?.invokeMethod("tagAvailable", null)
    }
}
