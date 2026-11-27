package life.musicboxbeats.radio

/** Все адреса в одном месте. */
object Config {
    const val STREAM_URL = "https://myradio24.org/brillancia"
    const val STATUS_URL = "https://myradio24.com/users/brillancia/status.json"

    /** products.json с GitHub (см. README). Пусто — приложение само разбирает страницу магазина. */
    const val FEED_URL = "https://raw.githubusercontent.com/AlexPioneer75/musicboxbeats-radio/main/feed/products.json"

    const val STORE_ID = 208881
    const val STORE_URL = "https://marketplace.secondlife.com/stores/$STORE_ID"

    const val STATUS_INTERVAL_MS = 15_000L
    const val SHOP_REFRESH_MS = 3 * 60 * 60 * 1000L
    const val HIDE_DEMO = true
}

/** Тексты интерфейса RU / EN (переключаются прямо в приложении). */
object Strings {
    private val ru = mapOf(
        "onair" to "В ЭФИРЕ", "offair" to "НЕ В ЭФИРЕ",
        "listeners" to "%d слушателей", "all" to "Все товары →",
        "new" to "НОВОЕ", "loading" to "Загружаем новинки…",
        "error" to "Не удалось загрузить витрину", "play" to "Слушать",
        "pause" to "Пауза", "share" to "Поделиться",
        "share_text" to "Слушаю MusicBox Beats Radio: https://musicboxbeats.life/",
    )
    private val en = mapOf(
        "onair" to "ON AIR", "offair" to "OFF AIR",
        "listeners" to "%d listening", "all" to "All items →",
        "new" to "NEW", "loading" to "Loading new arrivals…",
        "error" to "Couldn't load the store", "play" to "Play",
        "pause" to "Pause", "share" to "Share",
        "share_text" to "Listening to MusicBox Beats Radio: https://musicboxbeats.life/",
    )

    fun get(lang: String, key: String): String = (if (lang == "ru") ru else en)[key] ?: key
}
