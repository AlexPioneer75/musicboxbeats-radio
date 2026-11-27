"""
build_feed.py — собирает products.json с новинками магазина BRILLANCIA.

Запуск:  python build_feed.py            (по умолчанию 1 страница = 48 новинок)
         python build_feed.py --pages 2 --keep-demo

Файл products.json потом читают приложения Windows и Android.
Запускается автоматически по расписанию через GitHub Actions (.github/workflows/feed.yml).
"""
import argparse
import json
import time
from datetime import datetime, timezone
from pathlib import Path

import requests

from sl_parser import parse_store_page, store_page_url

STORE_ID = 208881
OUT_FILE = Path(__file__).with_name("products.json")
HEADERS = {"User-Agent": "MusicBoxBeatsRadio-Feed/1.0 (+https://musicboxbeats.life)"}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pages", type=int, default=1, help="сколько страниц новинок брать (по 48)")
    ap.add_argument("--keep-demo", action="store_true", help="не отбрасывать DEMO-товары")
    ap.add_argument("--out", type=Path, default=OUT_FILE)
    args = ap.parse_args()

    # Старый файл нужен, чтобы помнить, когда товар впервые появился
    old = {}
    if args.out.exists():
        try:
            old = {p["id"]: p for p in json.loads(args.out.read_text("utf-8"))["products"]}
        except (ValueError, KeyError):
            pass

    now = datetime.now(timezone.utc).isoformat(timespec="seconds")
    products: list[dict] = []
    with requests.Session() as s:
        s.headers.update(HEADERS)
        for page in range(1, args.pages + 1):
            r = s.get(store_page_url(STORE_ID, page), timeout=30)
            r.raise_for_status()
            products += parse_store_page(r.text)
            time.sleep(2)  # бережно к серверу Second Life

    if not args.keep_demo:
        products = [p for p in products if not p["demo"]]

    if not products:
        # Скорее всего поменялась вёрстка — не затираем рабочий файл пустым
        raise SystemExit("Ни одного товара не найдено — проверьте sl_parser.py")

    for p in products:
        p["first_seen"] = old.get(p["id"], {}).get("first_seen", now)

    feed = {"store": "BRILLANCIA", "store_url": f"https://marketplace.secondlife.com/stores/{STORE_ID}",
            "updated": now, "products": products}
    args.out.write_text(json.dumps(feed, ensure_ascii=False, indent=1), "utf-8")
    print(f"OK: {len(products)} товаров → {args.out}")


if __name__ == "__main__":
    main()
