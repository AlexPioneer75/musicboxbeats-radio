package life.musicboxbeats.radio

import android.content.ComponentName
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyGridItemSpanScope
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedIconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import coil.compose.AsyncImage
import com.google.common.util.concurrent.ListenableFuture
import kotlinx.coroutines.delay
import java.util.Locale

// Палитра (та же, что в макете и в Windows-версии)
private val Bg = Color(0xFF0E0D0C)
private val Card = Color(0xFF16140F)
private val Line = Color(0xFF2A2621)
private val Ph = Color(0xFF1A1815)
private val Gold = Color(0xFFD9B26A)
private val TextMain = Color(0xFFF2EEE6)
private val TextMuted = Color(0xFFA89F92)
private val LiveBg = Color(0xFF3A1714)
private val LiveFg = Color(0xFFFF8A7A)

class MainActivity : ComponentActivity() {
    private var controllerFuture: ListenableFuture<MediaController>? = null
    private var controller: MediaController? = null
    private val isPlaying = mutableStateOf(false)
    private lateinit var prefs: SharedPreferences

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        prefs = getSharedPreferences("mbb", MODE_PRIVATE)
        val sysLang = if (Locale.getDefault().language == "ru") "ru" else "en"

        setContent {
            var lang by remember { mutableStateOf(prefs.getString("lang", sysLang) ?: sysLang) }
            RadioScreen(
                lang = lang,
                onLang = { lang = it; prefs.edit().putString("lang", it).apply() },
                playing = isPlaying.value,
                onPlay = this::togglePlay,
                onShare = { share(lang) },
                onOpen = this::openUrl,
                prefs = prefs,
            )
        }
    }

    // Подключаемся к фоновому сервису плеера, пока экран виден
    override fun onStart() {
        super.onStart()
        val token = SessionToken(this, ComponentName(this, PlaybackService::class.java))
        val future = MediaController.Builder(this, token).buildAsync()
        controllerFuture = future
        future.addListener({
            val c = runCatching { future.get() }.getOrNull() ?: return@addListener
            controller = c
            isPlaying.value = c.playWhenReady
            c.addListener(object : Player.Listener {
                override fun onPlayWhenReadyChanged(playWhenReady: Boolean, reason: Int) {
                    isPlaying.value = playWhenReady
                }
            })
        }, ContextCompat.getMainExecutor(this))
    }

    override fun onStop() {
        controllerFuture?.let { MediaController.releaseFuture(it) }
        controller = null
        super.onStop()
    }

    private fun togglePlay() {
        val c = controller ?: return
        if (c.playWhenReady) {
            c.pause()                 // playWhenReady = false → кнопка переключится
            c.stop()                  // для живого эфира стоп, а не пауза — не копим буфер
        } else {
            c.seekToDefaultPosition() // всегда «с эфира»
            c.prepare()
            c.play()
        }
    }

    private fun share(lang: String) {
        val i = Intent(Intent.ACTION_SEND).setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, Strings.get(lang, "share_text"))
        startActivity(Intent.createChooser(i, Strings.get(lang, "share")))
    }

    private fun openUrl(url: String) = startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
}

@Composable
private fun RadioScreen(
    lang: String,
    onLang: (String) -> Unit,
    playing: Boolean,
    onPlay: () -> Unit,
    onShare: () -> Unit,
    onOpen: (String) -> Unit,
    prefs: SharedPreferences,
) {
    fun t(k: String) = Strings.get(lang, k)
    var status by remember { mutableStateOf<RadioStatus?>(null) }
    var products by remember { mutableStateOf<List<Product>>(emptyList()) }
    var newIds by remember { mutableStateOf<Set<String>>(emptySet()) }
    var loadFailed by remember { mutableStateOf(false) }

    // Опрос status.json (не чаще раза в 15 с — требование myradio24)
    LaunchedEffect(Unit) {
        while (true) {
            Api.status()?.let { status = it }
            delay(Config.STATUS_INTERVAL_MS)
        }
    }
    // Витрина: при запуске и раз в 3 часа
    LaunchedEffect(Unit) {
        while (true) {
            val list = Api.products()
            if (list.isNotEmpty()) {
                val seen = prefs.getStringSet("seen", emptySet()) ?: emptySet()
                if (seen.isNotEmpty()) newIds = newIds + list.map { it.id }.filter { it !in seen }
                prefs.edit().putStringSet("seen", seen + list.map { it.id }).apply()
                products = list
                loadFailed = false
            } else if (products.isEmpty()) loadFailed = true
            delay(Config.SHOP_REFRESH_MS)
        }
    }

    val full: LazyGridItemSpanScope.() -> GridItemSpan = { GridItemSpan(maxLineSpan) }

    LazyVerticalGrid(
        columns = GridCells.Fixed(2),
        modifier = Modifier.fillMaxSize().background(Bg).systemBarsPadding(),
        contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 24.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        // --- шапка: логотип + RU/EN
        item(span = full) {
            Row(
                Modifier.fillMaxWidth().height(56.dp).padding(start = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text("MUSICBOX", color = TextMain, fontWeight = FontWeight.Black, fontSize = 16.sp)
                Text(" BEATS", color = Gold, fontWeight = FontWeight.Black, fontSize = 16.sp)
                Spacer(Modifier.weight(1f))
                LangSwitch(lang, onLang)
            }
        }

        // --- карточка плеера
        item(span = full) {
            Column(
                Modifier.clip(RoundedCornerShape(20.dp)).background(Card)
                    .border(1.dp, Line, RoundedCornerShape(20.dp)).padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        Modifier.size(104.dp).clip(RoundedCornerShape(12.dp)).background(Ph),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text("♪", color = Color(0xFF5E564C), fontSize = 36.sp)
                        status?.coverUrl?.let {
                            AsyncImage(it, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
                        }
                    }
                    Spacer(Modifier.width(14.dp))
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        val online = status?.online ?: true
                        Text(
                            "● " + t(if (online) "onair" else "offair"),
                            color = if (online) LiveFg else TextMuted, fontSize = 10.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier.clip(CircleShape).background(if (online) LiveBg else Line)
                                .padding(horizontal = 8.dp, vertical = 3.dp),
                        )
                        Text(status?.title ?: "MusicBox Beats Radio", color = TextMain, fontSize = 17.sp,
                            fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        Text(status?.artist ?: "BRILLANCIA", color = TextMuted, fontSize = 13.sp, maxLines = 1,
                            overflow = TextOverflow.Ellipsis)
                        status?.listeners?.let {
                            Text(t("listeners").format(it), color = Color(0xFF8C8377), fontSize = 12.sp)
                        }
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    IconButton(
                        onClick = onPlay,
                        modifier = Modifier.size(56.dp).clip(CircleShape).background(Gold),
                    ) {
                        if (playing) PauseGlyph() else
                            Icon(Icons.Filled.PlayArrow, t("play"), tint = Bg, modifier = Modifier.size(30.dp))
                    }
                    Spacer(Modifier.weight(1f))
                    OutlinedIconButton(onClick = onShare, border = BorderStroke(1.dp, Line)) {
                        Icon(Icons.Filled.Share, t("share"), tint = TextMuted)
                    }
                }
            }
        }

        // --- заголовок витрины
        item(span = full) {
            Row(Modifier.padding(top = 10.dp, start = 4.dp), verticalAlignment = Alignment.Bottom) {
                Column {
                    Text("SECOND LIFE", color = Gold, fontSize = 10.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.5.sp)
                    Text("BRILLANCIA", color = TextMain, fontSize = 18.sp, fontWeight = FontWeight.Black)
                }
                Spacer(Modifier.weight(1f))
                Text(t("all"), color = Gold, fontSize = 13.sp,
                    modifier = Modifier.clickable { onOpen(Config.STORE_URL) }.padding(10.dp))
            }
        }

        if (products.isEmpty()) {
            item(span = full) {
                Text(t(if (loadFailed) "error" else "loading"), color = TextMuted, fontSize = 13.sp,
                    modifier = Modifier.padding(4.dp))
            }
        }

        // --- товары
        items(products, key = { it.id }) { p ->
            Column(Modifier.clickable { onOpen(p.url) }, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Box(Modifier.fillMaxWidth().height(150.dp).clip(RoundedCornerShape(12.dp)).background(Ph)) {
                    AsyncImage(p.image, p.title, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
                    if (p.id in newIds) {
                        Text(t("new"), color = Bg, fontSize = 9.sp, fontWeight = FontWeight.Black,
                            modifier = Modifier.padding(8.dp).clip(RoundedCornerShape(6.dp)).background(Gold)
                                .padding(horizontal = 7.dp, vertical = 3.dp))
                    }
                }
                Text(p.title, color = TextMain, fontSize = 13.sp, fontWeight = FontWeight.Medium,
                    maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text(p.price?.let { "L$ %,d".format(Locale.US, it) } ?: "L$ —", color = Gold,
                    fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
private fun LangSwitch(lang: String, onLang: (String) -> Unit) {
    Row(
        Modifier.clip(RoundedCornerShape(10.dp)).background(Card).border(1.dp, Line, RoundedCornerShape(10.dp))
            .padding(3.dp),
    ) {
        listOf("ru", "en").forEach { code ->
            val active = code == lang
            Box(
                Modifier.size(width = 44.dp, height = 32.dp).clip(RoundedCornerShape(8.dp))
                    .background(if (active) Gold else Color.Transparent)
                    .clickable { onLang(code) },
                contentAlignment = Alignment.Center,
            ) {
                Text(code.uppercase(), color = if (active) Bg else TextMuted, fontSize = 12.sp,
                    fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

/** Значок паузы (в базовом наборе иконок его нет). */
@Composable
private fun PauseGlyph() {
    Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
        repeat(2) { Box(Modifier.size(width = 5.dp, height = 18.dp).clip(RoundedCornerShape(1.dp)).background(Bg)) }
    }
}
