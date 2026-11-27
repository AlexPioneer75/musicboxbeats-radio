package life.musicboxbeats.radio

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import org.jsoup.Jsoup
import java.net.HttpURLConnection
import java.net.URL

data class RadioStatus(
    val online: Boolean,
    val title: String,
    val artist: String,
    val coverUrl: String?,
    val listeners: Int?,
)

data class Product(
    val id: String,
    val title: String,
    val url: String,
    val image: String,
    val price: Int?,
    val demo: Boolean,
)

/** Сетевые запросы. Всё выполняется в фоне (Dispatchers.IO). */
object Api {
    private const val UA = "MusicBoxBeatsRadio-Android/1.0"
    private const val SL = "https://marketplace.secondlife.com"

    private fun httpGet(url: String): String {
        val c = URL(url).openConnection() as HttpURLConnection
        c.setRequestProperty("User-Agent", UA)
        c.connectTimeout = 15_000
        c.readTimeout = 20_000
        return try {
            c.inputStream.bufferedReader().use { it.readText() }
        } finally {
            c.disconnect()
        }
    }

    /** Что сейчас в эфире — status.json от myradio24. */
    suspend fun status(): RadioStatus? = withContext(Dispatchers.IO) {
        runCatching {
            val j = JSONObject(httpGet(Config.STATUS_URL))
            val img = j.optString("img").takeIf { it.isNotBlank() }
            RadioStatus(
                online = j.optString("online", "1") == "1",
                title = j.optString("songtitle").ifBlank { j.optString("song") }
                    .ifBlank { "MusicBox Beats Radio" },
                artist = j.optString("artist").ifBlank { "BRILLANCIA" },
                coverUrl = img?.let { if (it.startsWith("http")) it else "https://myradio24.com/" + it.trimStart('/') },
                listeners = if (j.has("listeners")) j.optInt("listeners") else null,
            )
        }.getOrNull()
    }

    /** Новинки магазина: сначала products.json, иначе разбор страницы маркетплейса. */
    suspend fun products(): List<Product> = withContext(Dispatchers.IO) {
        val items = runCatching {
            if (Config.FEED_URL.isNotBlank()) fromFeed(httpGet(Config.FEED_URL)) else fromStoreHtml(
                httpGet("$SL/stores/${Config.STORE_ID}?search%5Bsort%5D=released_at_desc&search%5Bper_page%5D=48")
            )
        }.getOrDefault(emptyList())
        if (Config.HIDE_DEMO) items.filterNot { it.demo } else items
    }

    private fun fromFeed(json: String): List<Product> {
        val arr = JSONObject(json).getJSONArray("products")
        return (0 until arr.length()).map { i ->
            val p = arr.getJSONObject(i)
            Product(
                id = p.getString("id"), title = p.optString("title"), url = p.getString("url"),
                image = p.optString("image"), price = if (p.isNull("price")) null else p.optInt("price"),
                demo = p.optBoolean("demo"),
            )
        }.filter { it.image.isNotBlank() }
    }

    /** Та же логика, что в feed/sl_parser.py — ищем ссылки на товары и картинки по шаблону. */
    private fun fromStoreHtml(html: String): List<Product> {
        val doc = Jsoup.parse(html, SL)
        val itemRe = Regex("^/(?:p|s)/[^/?#]+/(\\d+)")
        val priceRe = Regex("L\\$\\s*([\\d,]+)")
        val result = LinkedHashMap<String, Product>()

        for (a in doc.select("a[href]")) {
            val href = a.attr("href").removePrefix(SL)
            val id = itemRe.find(href)?.groupValues?.get(1) ?: continue
            val old = result[id]
            val img = a.select("img").firstNotNullOfOrNull { el ->
                (el.attr("data-src").ifBlank { el.attr("src") }).takeIf { "slm-assets" in it }
            }?.replace(Regex("/(thumbnail|regular|small)/"), "/view_large/")
            var title = a.attr("title").ifBlank { a.text() }.ifBlank { a.selectFirst("img")?.attr("alt") ?: "" }.trim()
            if (old != null && old.title.length >= title.length) title = old.title

            // цена — в ближайшем родителе, где нет ссылок на другие товары
            var price = old?.price
            var parent = a.parent()
            var depth = 0
            while (price == null && parent != null && depth < 5) {
                val others = parent.select("a[href]").any { o ->
                    itemRe.find(o.attr("href").removePrefix(SL))?.groupValues?.get(1)?.let { it != id } == true
                }
                if (others) break
                priceRe.find(parent.text())?.let { price = it.groupValues[1].replace(",", "").toIntOrNull() }
                parent = parent.parent(); depth++
            }
            val clean = title.trimEnd('.', ' ', '…')
            result[id] = Product(
                id = id, title = clean, url = SL + href.substringBefore('?'),
                image = old?.image?.takeIf { it.isNotBlank() } ?: img.orEmpty(), price = price,
                demo = clean.uppercase().let { it.startsWith("DEMO") || " DEMO" in it },
            )
        }
        return result.values.filter { it.image.isNotBlank() }
    }
}
