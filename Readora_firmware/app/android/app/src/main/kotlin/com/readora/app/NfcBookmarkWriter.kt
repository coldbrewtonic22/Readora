package com.readora.app

import android.app.Activity
import android.nfc.FormatException
import android.nfc.NdefMessage
import android.nfc.NdefRecord
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.Ndef
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.Executors

internal class NfcBookmarkWriter(
    private val activity: Activity,
    private val onReaderMode: (Boolean) -> Unit,
    private val onWriting: () -> Unit,
) {
    private class WriteFailure(val code: String) : Exception()
    private class Request(val id: String, val result: MethodChannel.Result) {
        var writing = false
        var timeout: Runnable? = null
    }

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var request: Request? = null
    private var adapter: NfcAdapter? = null

    fun start(id: String?, nfc: NfcAdapter?, result: MethodChannel.Result) {
        if (id == null || !Regex("^[a-z0-9]{12}$").matches(id)) {
            result.error("invalid", null, null)
            return
        }
        if (nfc?.isEnabled != true) {
            result.error("unavailable", null, null)
            return
        }
        if (request != null) {
            result.error("busy", null, null)
            return
        }
        val current = Request(id, result)
        request = current
        adapter = nfc
        onReaderMode(true)
        try {
            nfc.enableReaderMode(
                activity, { tag -> main.post { discovered(current, tag) } },
                NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_NO_PLATFORM_SOUNDS,
                null,
            )
        } catch (_: RuntimeException) {
            finish(current, null, "unavailable")
            return
        }
        current.timeout = Runnable { finish(current, null, "timeout") }.also {
            main.postDelayed(it, 30_000)
        }
    }

    fun cancel(): Boolean {
        val current = request ?: return true
        if (current.writing) return false
        finish(current, null, "cancelled")
        return true
    }

    fun close() {
        cancel()
        worker.shutdown()
    }

    private fun discovered(current: Request, tag: Tag) {
        if (request !== current || current.writing) return
        current.writing = true
        current.timeout?.let(main::removeCallbacks)
        onWriting()
        worker.execute {
            try {
                val uid = writeAndVerify(tag, current.id)
                main.post { finish(current, uid, null) }
            } catch (failure: WriteFailure) {
                main.post { finish(current, null, failure.code) }
            } catch (_: IOException) {
                main.post { finish(current, null, "incomplete") }
            } catch (_: FormatException) {
                main.post { finish(current, null, "incomplete") }
            } catch (_: RuntimeException) {
                main.post { finish(current, null, "incomplete") }
            }
        }
    }

    private fun finish(current: Request, uid: String?, error: String?) {
        if (request !== current) return
        request = null
        current.timeout?.let(main::removeCallbacks)
        try {
            adapter?.disableReaderMode(activity)
        } catch (_: RuntimeException) {
            // The activity or NFC service may have stopped during a write.
        }
        adapter = null
        onReaderMode(false)
        if (error == null) current.result.success(uid)
        else current.result.error(error, null, null)
    }

    private fun writeAndVerify(tag: Tag, id: String): String {
        val uid = tag.id.takeIf { it?.size == 7 } ?: throw WriteFailure("unsupported")
        val message = NdefMessage(arrayOf(
            NdefRecord.createUri("readora://tag/$id"),
            NdefRecord.createApplicationRecord(activity.packageName),
        ))
        val expected = message.toByteArray()
        val ndef = Ndef.get(tag) ?: throw WriteFailure("unsupported")
        ndef.use {
            it.connect()
            val existing = it.ndefMessage
            if (existing?.toByteArray()?.contentEquals(expected) == true) {
                return uid.toHex()
            }
            val blank = existing == null || existing.records.all { record ->
                record.tnf == NdefRecord.TNF_EMPTY && record.payload.isEmpty() &&
                    record.type.isEmpty() && record.id.isEmpty()
            }
            if (!blank) throw WriteFailure("occupied")
            if (!it.isWritable || it.maxSize < expected.size) throw WriteFailure("not_writable")
            it.writeNdefMessage(message)
            if (it.ndefMessage?.toByteArray()?.contentEquals(expected) != true) {
                throw WriteFailure("incomplete")
            }
        }
        return uid.toHex()
    }

    private fun ByteArray.toHex(): String = joinToString("") {
        (it.toInt() and 0xFF).toString(16).padStart(2, '0')
    }
}
