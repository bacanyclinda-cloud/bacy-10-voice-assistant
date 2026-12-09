package com.livekit.example.VoiceAssistantFlutter

import android.app.DownloadManager
import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/** Android owns the transfer, so closing the Flutter route cannot cancel it. */
internal class BacyModelDownload(private val context: Context) {
    private val manager = context.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
    private val prefs = context.getSharedPreferences("bacy_model_download", Context.MODE_PRIVATE)
    private val gemmaSource = "https://huggingface.co/litert-community/gemma-4-E4B-it-litert-lm/resolve/28299f30ee4d43294517a4ac93abd6163412f07f/gemma-4-E4B-it.litertlm"

    private val qwenSource = "https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/dd26da440ef0330c47919d1ecae0966d24022222/qwen2.5-1.5b-instruct-q4_k_m.gguf"

    fun register(messenger: BinaryMessenger) {
        registerModel(messenger, "bacy10/model-download", false)
        registerModel(messenger, "bacy10/qwen-download", true)
        BacyInstalledVoice(context).register(messenger)
    }

    private fun registerModel(messenger: BinaryMessenger, channel: String, qwen: Boolean) {
        val prefs = if (qwen) context.getSharedPreferences("bacy_qwen_download", Context.MODE_PRIVATE) else this.prefs
        val size = if (qwen) 1117320736L else 3659530240L
        MethodChannel(messenger, channel).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(status(prefs, size))
                    "start" -> result.success(start(prefs, size, qwen))
                    "discard" -> {
                        manager.remove(prefs.getLong("id", -1L))
                        prefs.edit().clear().apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("MODEL_DOWNLOAD", "Android could not access the model download.", null)
            }
        }
    }

    private fun start(prefs: android.content.SharedPreferences, size: Long, qwen: Boolean): Map<String, Any> {
        val current = status(prefs, size)["state"]
        if (current == "pending" || current == "ready") return status(prefs, size)
        val old = prefs.getLong("id", -1L)
        if (old != -1L) manager.remove(old)
        val name = if (qwen) "qwen-${UUID.randomUUID()}.gguf" else "gemma-${UUID.randomUUID()}.litertlm"
        val request = DownloadManager.Request(Uri.parse(if (qwen) qwenSource else gemmaSource))
            .setTitle(if (qwen) "BACY Orbit: Qwen" else "BACY 10: Gemma 4")
            .setDescription("Offline AI model")
            .setAllowedOverMetered(false)
            .setAllowedOverRoaming(false)
            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
            .setDestinationInExternalFilesDir(context, "bacy-models", name)
        val id = manager.enqueue(request)
        if (!prefs.edit().putLong("id", id).putString("file", name).commit()) {
            manager.remove(id)
            throw IllegalStateException("Could not retain download ID.")
        }
        return status(prefs, size)
    }

    private fun status(prefs: android.content.SharedPreferences, size: Long): Map<String, Any> {
        val id = prefs.getLong("id", -1L)
        if (id == -1L) return mapOf("state" to "none")
        val cursor = manager.query(DownloadManager.Query().setFilterById(id))
            ?: return mapOf("state" to "failed")
        cursor.use {
            if (!it.moveToFirst()) return mapOf("state" to "failed")
            val state = it.getInt(it.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
            val bytes = it.getLong(it.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR))
            if (state == DownloadManager.STATUS_FAILED) return mapOf("state" to "failed")
            if (state == DownloadManager.STATUS_SUCCESSFUL) {
                val name = prefs.getString("file", null) ?: return mapOf("state" to "failed")
                val dir = context.getExternalFilesDir("bacy-models") ?: return mapOf("state" to "failed")
                val model = File(dir, name)
                return if (model.isFile && model.length() == size) mapOf("state" to "ready", "path" to model.path)
                       else mapOf("state" to "failed")
            }
            return mapOf("state" to "pending", "bytes" to bytes)
        }
    }
}

// Keep offline replies out of the app's bundled ONNX speech engine. Android
// synthesizes through its text-to-speech service; only installed local voices qualify.
private class BacyInstalledVoice(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())
    private var engine: TextToSpeech? = null
    private var initialized = false
    private var pending: Pair<String, MethodChannel.Result>? = null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "bacy10/installed-voice").setMethodCallHandler { call, result ->
            when (call.method) {
                "speak" -> {
                    val text = call.argument<String>("text")?.trim().orEmpty()
                    if (text.isEmpty() || text.length > 1800 || pending != null) {
                        result.success(false)
                    } else {
                        val id = UUID.randomUUID().toString()
                        pending = Pair(id, result)
                        if (initialized) play(id, text) else {
                            try {
                                engine = TextToSpeech(context) { status ->
                                    main.post {
                                        if (pending?.first != id) return@post
                                        if (status == TextToSpeech.SUCCESS) {
                                            initialized = true
                                            play(id, text)
                                        } else {
                                            stop()
                                        }
                                    }
                                }
                            } catch (_: Exception) { stop() }
                        }
                    }
                }
                "stop" -> { stop(); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    private fun complete(id: String?, ok: Boolean) {
        val active = pending
        if (active != null && active.first == id) {
            pending = null
            active.second.success(ok)
        }
    }

    private fun stop() {
        complete(pending?.first, false)
        try { engine?.stop() } catch (_: Exception) {}
        try { engine?.shutdown() } catch (_: Exception) {}
        engine = null
        initialized = false
    }

    private fun play(id: String, text: String) {
        try {
            val tts = engine ?: return complete(id, false)
            val voice = tts.voices.orEmpty()
                .filter { !it.isNetworkConnectionRequired &&
                    it.locale.language == "en" &&
                    !it.features.orEmpty().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) }
                .sortedWith(compareByDescending<android.speech.tts.Voice> {
                    it.locale.country == "ZA"
                }.thenByDescending { it.quality })
                .firstOrNull() ?: return complete(id, false)
            if (tts.setVoice(voice) != TextToSpeech.SUCCESS || tts.voice?.name != voice.name) {
                return complete(id, false)
            }
            tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}
                override fun onDone(utteranceId: String?) { main.post { complete(utteranceId, true) } }
                @Deprecated("Required Android callback")
                override fun onError(utteranceId: String?) { main.post { complete(utteranceId, false) } }
                override fun onError(utteranceId: String?, errorCode: Int) { main.post { complete(utteranceId, false) } }
                override fun onStop(utteranceId: String?, interrupted: Boolean) { main.post { complete(utteranceId, false) } }
            })
            if (tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) {
                complete(id, false)
            }
        } catch (_: Exception) { complete(id, false) }
    }
}
