package com.fikrapp.app.audio

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import com.fikrapp.app.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.net.HttpURLConnection
import java.net.URL

@Serializable data class Reciter(val id: Int, val name: String, val style: String? = null) {
    val title: String get() = style?.let { "$name · $it" } ?: name
}
@Serializable data class AyahAudio(val verse: Int, val url: String)

/**
 * Talks to Fikr's own server (backend/, Cloudflare Worker) which holds the Quran Foundation
 * credentials — the app never sees the client secret. Same server as iOS.
 */
object RecitationService {
    private val json = Json { ignoreUnknownKeys = true }
    private val base = BuildConfig.FIKR_API_URL.trimEnd('/')
    private val chapterCache = HashMap<String, List<AyahAudio>>()

    val isConfigured: Boolean get() = base.isNotEmpty()
    var reciters by mutableStateOf<List<Reciter>>(emptyList())
        private set
    var lastError by mutableStateOf<String?>(null)
        private set

    @Serializable private data class RecitersResponse(val reciters: List<Reciter>)
    @Serializable private data class AudioResponse(val audio: List<AyahAudio>)

    suspend fun loadReciters() {
        if (!isConfigured || reciters.isNotEmpty()) return
        try {
            reciters = json.decodeFromString<RecitersResponse>(get("$base/reciters")).reciters
            lastError = null
        } catch (e: Exception) {
            lastError = "Couldn't load reciters. Check your connection."
        }
    }

    suspend fun audio(recitation: Int, surah: Int): List<AyahAudio> {
        val key = "$recitation-$surah"
        chapterCache[key]?.let { return it }
        val files = json.decodeFromString<AudioResponse>(get("$base/audio/$recitation/$surah")).audio
        chapterCache[key] = files
        return files
    }

    private suspend fun get(url: String): String = withContext(Dispatchers.IO) {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.connectTimeout = 20_000
        connection.readTimeout = 20_000
        try {
            if (connection.responseCode !in 200..299) throw IllegalStateException("HTTP ${connection.responseCode}")
            connection.inputStream.bufferedReader().use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }
}

/** Plays recitation ayah by ayah, continuing automatically, and exposes which ayah is playing. */
object AudioPlayer {
    var currentKey by mutableStateOf<String?>(null)
        private set
    var isPlaying by mutableStateOf(false)
        private set
    var isLoading by mutableStateOf(false)
        private set
    var errorMessage by mutableStateOf<String?>(null)

    private var player: ExoPlayer? = null

    suspend fun play(context: Context, surah: Int, from: Int, to: Int? = null, recitation: Int) {
        stop()
        isLoading = true
        errorMessage = null
        try {
            val files = RecitationService.audio(recitation, surah).filter { it.verse >= from && it.verse <= (to ?: Int.MAX_VALUE) }
            if (files.isEmpty()) throw IllegalStateException("No audio found for this passage.")
            val exo = ExoPlayer.Builder(context.applicationContext).build().apply {
                setAudioAttributes(
                    AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_SPEECH).build(),
                    true,
                )
                setMediaItems(files.map { MediaItem.Builder().setUri(it.url).setMediaId("$surah:${it.verse}").build() })
                addListener(object : Player.Listener {
                    override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
                        AudioPlayer.currentKey = mediaItem?.mediaId
                    }
                    override fun onIsPlayingChanged(playing: Boolean) {
                        AudioPlayer.isPlaying = playing
                    }
                    override fun onPlaybackStateChanged(state: Int) {
                        if (state == Player.STATE_ENDED) AudioPlayer.stop()
                    }
                })
                prepare()
                play()
            }
            player = exo
            currentKey = exo.currentMediaItem?.mediaId
        } catch (e: Exception) {
            errorMessage = if (e is IllegalStateException && e.message?.startsWith("No audio") == true) e.message
            else "Couldn't reach the audio server. Check your connection."
            stop()
        } finally {
            isLoading = false
        }
    }

    fun pause() { player?.pause() }
    fun resume() { player?.play() }

    fun stop() {
        player?.release()
        player = null
        currentKey = null
        isPlaying = false
    }

    val hasSession: Boolean get() = player != null
    fun isCurrent(surah: Int, ayah: Int) = currentKey == "$surah:$ayah"
}
