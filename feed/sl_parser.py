"""
sl_parser.py — разбор страницы магазина на Second Life Marketplace.

У маркетплейса нет официального API, поэтому разбираем HTML.
Разбор сделан «устойчивым»: ищем ссылки на товары и картинки по шаблонам,
а не по жёстким CSS-классам. Если Linden поменяет вёрстку, править нужно
только этот файл.
"""
import re
from urllib.parse import urljoin

from bs4 import BeautifulSoup

BASE_URL = "https://marketplace.secondlife.com"

# Ссылка на товар: /p/<slug>/<id>  (на всякий случай поддерживаем и /s/...)
ITEM_HREF_RE = re.compile(r"^/(?:p|s)/[^/?#]+/(\d+)")
# Цена: "L$ 1,399" или "L$1399"
PRICE_RE = re.compile(r"L\$\s*([\d,]+)")


def store_page_url(store_id: int, page: int = 1) -> str:
    """URL страницы магазина, отсортированной по новизне (новые сверху)."""
    return (
        f"{BASE_URL}/stores/{store_id}"
        f"?search%5Bsort%5D=released_at_desc&search%5Bper_page%5D=48&page={page}"
    )


def _best_image(tag) -> str | None:
    """Ищет картинку товара внутри тега и возвращает самую крупную версию."""
    for img in tag.find_all("img"):
        src = img.get("data-src") or img.get("src") or ""
        if "slm-assets" in src:
            # Миниатюры маленькие — пробуем взять крупный вариант
            return re.sub(r"/(thumbnail|regular|small)/", "/view_large/", src)
    return None


def _other_items_inside(tag, item_id: str) -> bool:
    """True, если в блоке есть ссылки на другие товары."""
    for a in tag.find_all("a", href=True):
        m = ITEM_HREF_RE.match(a["href"].replace(BASE_URL, ""))
        if m and m.group(1) != item_id:
            return True
    return False


def parse_store_page(html: str) -> list[dict]:
    """Возвращает список товаров со страницы в порядке их появления."""
    soup = BeautifulSoup(html, "html.parser")
    items: dict[str, dict] = {}

    for a in soup.find_all("a", href=True):
        href = a["href"].replace(BASE_URL, "")
        m = ITEM_HREF_RE.match(href)
        if not m:
            continue
        item_id = m.group(1)
        item = items.setdefault(item_id, {
            "id": item_id,
            "url": urljoin(BASE_URL, href.split("?")[0]),
            "title": "",
            "image": None,
            "price": None,
        })

        # Картинка
        if not item["image"]:
            item["image"] = _best_image(a)

        # Название: атрибут title (не обрезан) > текст ссылки > alt картинки
        title = (a.get("title") or a.get_text(" ", strip=True)).strip()
        if not title:
            img = a.find("img")
            title = (img.get("alt") or "").strip() if img else ""
        if len(title) > len(item["title"]):
            item["title"] = title

        # Цена: ищем в ближайших родительских блоках, но только пока блок
        # относится к ОДНОМУ товару (иначе схватим цену соседа)
        if item["price"] is None:
            parent = a
            for _ in range(5):
                parent = parent.parent
                if parent is None or _other_items_inside(parent, item_id):
                    break
                pm = PRICE_RE.search(parent.get_text(" ", strip=True))
                if pm:
                    item["price"] = int(pm.group(1).replace(",", ""))
                    break

    result = []
    for it in items.values():
        it["title"] = it["title"].rstrip(". …")
        it["demo"] = it["title"].upper().startswith("DEMO") or " DEMO" in it["title"].upper()
        if it["image"]:  # без картинки в витрине товар бесполезен
            result.append(it)
    return result
