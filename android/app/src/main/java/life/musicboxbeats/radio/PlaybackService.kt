package life.musicboxbeats.radio

import android.content.Intent
import android.os.Handler
import android.os.Looper
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService

/**
 * Фоновый сервис плеера. Media3 сам показывает уведомление с кнопками,
 * управление на экране блокировки и с Bluetooth-наушников.
 */
class PlaybackService : MediaSessionService() {
    private var session: MediaSession? = null
    private val handler = Handler(Looper.getMainLooper())

    override fun onCreate() {
        super.onCreate()
        val player = ExoPlayer.Builder(this)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(C.USAGE_MEDIA)
                    .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
                    .build(),
                /* handleAudioFocus = */ true,   // пауза при звонке и т.п.
            )
            .setHandleAudioBecomingNoisy(true)  // пауза, если выдернули наушники
            .setWakeMode(C.WAKE_MODE_NETWORK)    // не засыпать при выключенном экране
            .build()

        player.setMediaItem(
            MediaItem.Builder()
                .setUri(Config.STREAM_URL)
                .setMediaMetadata(
                    MediaMetadata.Builder()
                        .setTitle("MusicBox Beats Radio")
                        .setArtist("BRILLANCIA")
                        .build()
                )
                .build()
        )

        // Автопереподключение при обрыве потока
        player.addListener(object : Player.Listener {
            override fun onPlayerError(error: PlaybackException) {
                handler.postDelayed({
                    if (player.playWhenReady) {
                        player.seekToDefaultPosition()
                        player.prepare()
                    }
                }, 5_000)
            }
        })

        session = MediaSession.Builder(this, player).build()
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? = session

    /** Смахнули приложение из «недавних»: если не играет — закрываемся полностью. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        val p = session?.player
        if (p == null || !p.playWhenReady) stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        session?.run {
            player.release()
            release()
        }
        session = null
        super.onDestroy()
    }
}
