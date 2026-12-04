package com.readora.app

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.text.Html
import android.util.Xml
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.io.MemoryUsageSetting
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.text.PDFTextStripper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.xmlpull.v1.XmlPullParser
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.net.URI
import java.util.Locale
import java.util.concurrent.Executors
import kotlin.math.roundToInt

internal class EbookChannel(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "readora/ebook")
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var voice: TextToSpeech? = null
    private var initialized = false
    private var initializing: MethodChannel.Result? = null
    private var utterance: Pair<String, MethodChannel.Result>? = null
    private var sequence = 0L

    init {
        PDFBoxResourceLoader.init(context.applicationContext)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "inspect", "page", "pageText" -> executor.execute {
                    try {
                        val file = privateFile(call.argument<String>("path"))
                        val index = call.argument<Int>("index") ?: 0
                        val value = when (call.method) {
                            "page" -> render(file, index)
                            "pageText" -> pdfText(file, index)
                            else -> if (file.extension == "pdf") inspectPdf(file) else inspectEpub(file)
                        }
                        main.post { result.success(value) }
                    } catch (_: Exception) {
                        main.post { result.error("ebook_file", null, null) }
                    }
                }
                "voice" -> prepareVoice(result)
                "speak" -> speak(
                    call.argument<String>("text").orEmpty(),
                    (call.argument<Double>("rate") ?: 1.0).toFloat(),
                    result,
                )
                "stop" -> {
                    stop()
                    result.success(null)
                }
                "voiceSettings" -> {
                    try {
                        context.startActivity(Intent("com.android.settings.TTS_SETTINGS"))
                    } catch (_: android.content.ActivityNotFoundException) {
                        context.startActivity(Intent(Settings.ACTION_SETTINGS))
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun privateFile(path: String?): File {
        val file = File(requireNotNull(path)).canonicalFile
        val dataRoot = File(context.applicationInfo.dataDir).canonicalPath + File.separator
        require(file.path.startsWith(dataRoot))
        require(file.isFile && file.extension in setOf("pdf", "epub"))
        return file
    }

    private fun inspectPdf(file: File): Map<String, Any> {
        withPdf(file) { renderer ->
            require(renderer.pageCount > 0)
            renderer.openPage(0).close()
            return mapOf("pages" to renderer.pageCount)
        }
    }

    private inline fun <T> withPdf(file: File, action: (PdfRenderer) -> T): T {
        val descriptor = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
        val renderer = try {
            PdfRenderer(descriptor)
        } catch (error: Exception) {
            descriptor.close()
            throw error
        }
        return renderer.use(action)
    }

    private fun render(file: File, index: Int): ByteArray = withPdf(file) { renderer ->
        renderer.openPage(index).use { page ->
            val scale = 1600.0 / maxOf(page.width, page.height)
            val width = (page.width * scale).roundToInt().coerceAtLeast(1)
            val height = (page.height * scale).roundToInt().coerceAtLeast(1)
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            try {
                bitmap.eraseColor(Color.WHITE)
                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                ByteArrayOutputStream().use { output ->
                    check(bitmap.compress(Bitmap.CompressFormat.PNG, 100, output))
                    output.toByteArray()
                }
            } finally {
                bitmap.recycle()
            }
        }
    }

    private fun pdfText(file: File, index: Int): String {
        return PDDocument.load(file, MemoryUsageSetting.setupMixed(16L * 1024L * 1024L)).use { pdf ->
            require(!pdf.isEncrypted && index in 0 until pdf.numberOfPages)
            PDFTextStripper().apply {
                startPage = index + 1
                endPage = index + 1
                sortByPosition = true
            }.getText(pdf).trim()
        }
    }

    private fun inspectEpub(file: File): Map<String, Any> = EpubArchive.read(file)

    private fun prepareVoice(result: MethodChannel.Result) {
        if (initialized) {
            result.success(hasVietnameseVoice())
            return
        }
        if (initializing != null) {
            result.success(false)
            return
        }
        initializing = result
        voice = TextToSpeech(context.applicationContext) { status ->
            main.post {
                val pending = initializing ?: return@post
                initializing = null
                initialized = status == TextToSpeech.SUCCESS
                if (initialized) {
                    voice?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(id: String) = Unit
                        override fun onDone(id: String) = complete(id, true)
                        @Deprecated("Required by UtteranceProgressListener")
                        override fun onError(id: String) = complete(id, false)
                    })
                } else {
                    voice?.shutdown()
                    voice = null
                }
                pending.success(hasVietnameseVoice())
            }
        }
    }

    private fun hasVietnameseVoice(): Boolean {
        val engine = voice ?: return false
        return initialized && engine.setLanguage(Locale.forLanguageTag("vi-VN")) >= TextToSpeech.LANG_AVAILABLE
    }

    private fun speak(text: String, rate: Float, result: MethodChannel.Result) {
        val engine = voice
        if (engine == null || !hasVietnameseVoice() || text.isBlank() ||
            text.length > TextToSpeech.getMaxSpeechInputLength()
        ) {
            result.success(false)
            return
        }
        stop()
        val id = (++sequence).toString()
        utterance = id to result
        engine.setSpeechRate(rate.coerceIn(0.5f, 2f))
        if (engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) == TextToSpeech.ERROR) {
            complete(id, false)
        }
    }

    private fun complete(id: String, ok: Boolean) {
        main.post {
            val current = utterance ?: return@post
            if (current.first != id) return@post
            utterance = null
            current.second.success(ok)
        }
    }

    private fun stop() {
        val current = utterance
        utterance = null
        voice?.stop()
        current?.second?.success(false)
    }

    fun close() {
        channel.setMethodCallHandler(null)
        executor.shutdownNow()
        stop()
        initializing?.success(false)
        initializing = null
        voice?.shutdown()
        voice = null
    }
}

private object EpubArchive {
    private const val MAX_ENTRY = 2 * 1024 * 1024
    private const val MAX_DOCUMENT = 12 * 1024 * 1024
    private val unsafeMarkup = Regex("(?is)<(script|style)\\b[^>]*>.*?</\\1\\s*>")
    private val heading = Regex("(?is)<h[1-3]\\b[^>]*>(.*?)</h[1-3]\\s*>")

    fun read(file: File): Map<String, Any> = java.util.zip.ZipFile(file).use { archive ->
        fun entry(name: String): InputStream {
            val entry = requireNotNull(archive.getEntry(name))
            require(entry.size in 1..MAX_ENTRY.toLong())
            return archive.getInputStream(entry)
        }

        val packagePaths = mutableListOf<String>()
        entry("META-INF/container.xml").use { input ->
            scan(input) { parser ->
                if (parser.eventType == XmlPullParser.START_TAG && parser.name == "rootfile") {
                    parser.getAttributeValue(null, "full-path")?.let(packagePaths::add)
                }
            }
        }
        val packagePath = packagePaths.first()
        val manifest = mutableMapOf<String, String>()
        val spine = mutableListOf<String>()
        var title = ""
        val authors = mutableListOf<String>()
        entry(packagePath).use { input ->
            scan(input) { parser ->
                if (parser.eventType == XmlPullParser.START_TAG) {
                    when (parser.name) {
                        "title" -> if (title.isEmpty()) title = parser.nextText().trim()
                        "creator" -> parser.nextText().trim().takeIf(String::isNotEmpty)?.let(authors::add)
                        "item" -> {
                            val id = parser.getAttributeValue(null, "id")
                            val href = parser.getAttributeValue(null, "href")
                            if (id != null && href != null) manifest[id] = href
                        }
                        "itemref" -> if (parser.getAttributeValue(null, "linear") != "no") {
                            parser.getAttributeValue(null, "idref")?.let(spine::add)
                        }
                    }
                }
            }
        }
        var total = 0
        val chapters = spine.mapNotNull { id ->
            val href = URI(requireNotNull(manifest[id]))
            require(!href.isAbsolute && href.authority == null)
            val path = URI(null, null, "/" + packagePath, null).resolve(href).normalize().path
            require(path.startsWith("/") && !path.startsWith("/../"))
            val document = entry(path.removePrefix("/")).use { input ->
                input.readNBytesCompat(MAX_ENTRY)
            }
            total += document.size
            require(total <= MAX_DOCUMENT)
            val html = unsafeMarkup.replace(document.toString(Charsets.UTF_8), "")
            val text = Html.fromHtml(html, Html.FROM_HTML_MODE_COMPACT).toString().trim()
            if (text.isEmpty()) return@mapNotNull null
            val label = heading.find(html)?.groupValues?.get(1)?.let {
                Html.fromHtml(it, Html.FROM_HTML_MODE_COMPACT).toString().trim()
            }.orEmpty()
            mapOf("title" to label, "text" to text)
        }
        require(chapters.isNotEmpty())
        mapOf("title" to title.take(256), "authors" to authors.take(20), "chapters" to chapters)
    }

    private fun scan(input: InputStream, visit: (XmlPullParser) -> Unit) {
        val parser = Xml.newPullParser()
        parser.setFeature(XmlPullParser.FEATURE_PROCESS_NAMESPACES, true)
        parser.setFeature(XmlPullParser.FEATURE_PROCESS_DOCDECL, false)
        parser.setInput(input, null)
        while (parser.next() != XmlPullParser.END_DOCUMENT) visit(parser)
    }

    private fun InputStream.readNBytesCompat(limit: Int): ByteArray {
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(8192)
        while (true) {
            val count = read(buffer)
            if (count < 0) return output.toByteArray()
            require(output.size() + count <= limit)
            output.write(buffer, 0, count)
        }
    }
}
