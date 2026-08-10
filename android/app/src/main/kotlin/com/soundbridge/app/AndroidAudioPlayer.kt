package com.soundbridge.app

import android.content.Context
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.common.audio.AudioAttributes
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.MediaItemTransition
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.source.MediaSource

class AndroidAudioPlayer(private val context: Context) {
    private val exoPlayer = ExoPlayer.Builder(context)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .build(),
            true
        )
        .setHandleAudioBecomingNoisy(true)
        .setMediaSourceFactory(
            DefaultMediaSourceFactory(context)
                .setEnableCrossfade(true)
        )
        .build()

    init {
        exoPlayer.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                if (playbackState == Player.STATE_ENDED) {
                    // Next track handled by ConcatenatingMediaSource
                }
            }
        })
    }

    fun play(streamUrl: String) {
        val mediaItem = MediaItem.fromUri(streamUrl)
        exoPlayer.setMediaItem(mediaItem)
        exoPlayer.prepare()
        exoPlayer.play()
    }

    fun setQueue(mediaItems: List<MediaItem>) {
        val mediaSource = exoPlayer.mediaSourceFactory
            .createMediaSource(MediaItem.fromUri(mediaItems[0].mediaUri.toString()))
        
        // For gapless playback with crossfade
        val concatenatingSource = androidx.media3.exoplayer.source.ConcatenatingMediaSource(
            mediaItems.map { exoPlayer.mediaSourceFactory.createMediaSource(it) }
        )
        exoPlayer.setMediaSource(concatenatingSource)
        exoPlayer.prepare()
        exoPlayer.play()
    }

    fun pause() {
        exoPlayer.pause()
    }

    fun stop() {
        exoPlayer.stop()
    }

    fun seekTo(position: Long) {
        exoPlayer.seekTo(position)
    }

    fun seekToNext() {
        exoPlayer.seekToNext()
    }

    fun seekToPrevious() {
        exoPlayer.seekToPrevious()
    }

    fun setVolume(volume: Float) {
        exoPlayer.volume = volume
    }

    fun setPlaybackSpeed(speed: Float) {
        exoPlayer.playbackSpeed = speed
    }

    fun addListener(listener: Player.Listener) {
        exoPlayer.addListener(listener)
    }

    fun removeListener(listener: Player.Listener) {
        exoPlayer.removeListener(listener)
    }

    val playbackState: Int
        get() = exoPlayer.playbackState

    val currentPosition: Long
        get() = exoPlayer.currentPosition

    val duration: Long
        get() = exoPlayer.duration

    val bufferedPosition: Long
        get() = exoPlayer.bufferedPosition

    val isPlaying: Boolean
        get() = exoPlayer.playWhenReady && exoPlayer.playbackState == Player.STATE_READY

    fun release() {
        exoPlayer.release()
    }
}