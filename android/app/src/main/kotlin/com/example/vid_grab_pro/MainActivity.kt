package com.example.vid_grab_pro

import android.os.Handler
import android.os.Looper
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.example.vid_grab_pro/youtubedl"
        private const val PROGRESS_CHANNEL = "com.example.vid_grab_pro/youtubedl_progress"
    }

    private val executor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val initLock = Any()
    @Volatile
    private var isInitialized = false
    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    private fun ensureInitialized() {
        if (isInitialized) return
        synchronized(initLock) {
            if (isInitialized) return
            YoutubeDL.getInstance().init(applicationContext)
            FFmpeg.getInstance().init(applicationContext)
            try {
                YoutubeDL.getInstance().updateYoutubeDL(
                    applicationContext,
                    YoutubeDL.UpdateChannel.NIGHTLY
                )
            } catch (_: Exception) {
                // Ignore update failures (e.g. offline) and continue with bundled binary
            }
            isInitialized = true
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PROGRESS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "inspectVideo" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing URL", null)
                            return@setMethodCallHandler
                        }
                        executor.execute {
                            try {
                                ensureInitialized()
                                val infoRequest = YoutubeDLRequest(url).apply {
                                    addOption("--no-playlist")
                                    addOption("--no-warnings")
                                    addOption(
                                        "--extractor-args",
                                        "youtube:player-client=android_vr,tv,web_embedded"
                                    )
                                }
                                val info = YoutubeDL.getInstance().getInfo(infoRequest)
                                val formatsList = info.formats?.map { f ->
                                    mapOf(
                                        "width" to (f.width ?: 0),
                                        "height" to (f.height ?: 0),
                                        "vcodec" to (f.vcodec ?: "none")
                                    )
                                } ?: emptyList()

                                val payload = mapOf(
                                    "title" to (info.title ?: "YouTube Video"),
                                    "author" to (info.uploader ?: "YouTube"),
                                    "thumbnailUrl" to info.thumbnail,
                                    "formats" to formatsList
                                )
                                mainHandler.post { result.success(payload) }
                            } catch (e: Exception) {
                                mainHandler.post {
                                    result.error(
                                        "INSPECT_ERROR",
                                        e.message ?: "Failed to inspect video",
                                        null
                                    )
                                }
                            }
                        }
                    }

                    "downloadVideo" -> {
                        val taskId = call.argument<String>("taskId") ?: ""
                        val url = call.argument<String>("url") ?: ""
                        val format = call.argument<String>("format") ?: "video"
                        val targetHeight = call.argument<Int>("targetHeight") ?: 2160
                        val outputTemplate = call.argument<String>("outputTemplate") ?: ""

                        if (taskId.isBlank() || url.isBlank() || outputTemplate.isBlank()) {
                            result.error("INVALID_ARGS", "Missing download arguments", null)
                            return@setMethodCallHandler
                        }

                        executor.execute {
                            try {
                                ensureInitialized()
                                val request = YoutubeDLRequest(url).apply {
                                    addOption("--no-playlist")
                                    addOption("--no-part")
                                    addOption("--newline")
                                    addOption("--no-warnings")
                                    if (format == "mp3") {
                                        addOption(
                                            "--extractor-args",
                                            "youtube:player-client=ios,android,web,tv"
                                        )
                                        addOption("-f", "bestaudio[vcodec=none]/bestaudio/best")
                                        addOption("-x")
                                        addOption("--audio-format", "mp3")
                                        addOption("--audio-quality", "0")
                                    } else {
                                        addOption(
                                            "--extractor-args",
                                            "youtube:player-client=android_vr,tv,web_embedded"
                                        )
                                        addOption("-S", "res:$targetHeight,ext:mp4:m4a")
                                        addOption("-f", "bv*+ba/b")
                                        addOption("--merge-output-format", "mp4")
                                    }
                                    addOption("-o", outputTemplate)
                                }

                                YoutubeDL.getInstance().execute(request, taskId) { progress, _, line ->
                                    val event = mutableMapOf<String, Any?>(
                                        "taskId" to taskId,
                                        "progressPercent" to progress.toDouble(),
                                        "line" to line
                                    )
                                    mainHandler.post {
                                        eventSink?.success(event)
                                    }
                                }

                                mainHandler.post { result.success(true) }
                            } catch (e: YoutubeDL.CanceledException) {
                                mainHandler.post {
                                    result.error("CANCELLED", "Download cancelled", null)
                                }
                            } catch (e: Exception) {
                                mainHandler.post {
                                    result.error(
                                        "DOWNLOAD_ERROR",
                                        e.message ?: "Download failed",
                                        null
                                    )
                                }
                            }
                        }
                    }

                    "cancelDownload" -> {
                        val taskId = call.argument<String>("taskId") ?: ""
                        executor.execute {
                            try {
                                if (taskId.isNotBlank()) {
                                    YoutubeDL.getInstance().destroyProcessById(taskId)
                                }
                                mainHandler.post { result.success(true) }
                            } catch (e: Exception) {
                                mainHandler.post { result.success(false) }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
