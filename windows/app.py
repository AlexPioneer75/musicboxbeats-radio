"""
MusicBox Beats Radio — приложение для Windows 10/11.

Что умеет:
  • играет поток myradio24.org/brillancia, сам переподключается при обрыве;
  • показывает трек, обложку и число слушателей (status.json от myradio24);
  • витрина новинок магазина BRILLANCIA (Second Life Marketplace) с картинками;
  • уведомление Windows, когда в магазине появились новые товары;
  • RU / EN, выбор запоминается; сворачивание в трей; автозапуск с Windows.

Запуск из исходников:  pip install -r requirements.txt  →  python app.py
Сборка .exe:            build.bat
"""
import json
import sys
from datetime import datetime
from pathlib import Path

from PySide6.QtCore import QSettings, QSize, Qt, QTimer, QUrl, QLocale
from PySide6.QtGui import (QAction, QColor, QDesktopServices, QFont, QIcon, QPainter,
                           QPainterPath, QPixmap)
from PySide6.QtMultimedia import QAudioOutput, QMediaPlayer
from PySide6.QtNetwork import (QNetworkAccessManager, QNetworkDiskCache, QNetworkReply,
                               QNetworkRequest)
from PySide6.QtWidgets import (QApplication, QButtonGroup, QFrame, QGridLayout, QHBoxLayout,
                               QLabel, QMainWindow, QMenu, QPushButton, QScrollArea, QSlider,
                               QStyle, QSystemTrayIcon, QVBoxLayout, QWidget)

from i18n import STRINGS

# Общий парсер маркетплейса лежит в ../feed (им же пользуется GitHub Actions)
APP_DIR = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parent))
sys.path.insert(0, str(APP_DIR.parent / "feed"))
from sl_parser import parse_store_page, store_page_url  # noqa: E402

APP_NAME = "MusicBox Beats Radio"
UA = b"MusicBoxBeatsRadio-Windows/1.0"
GOLD = "#D9B26A"


# ---------------------------------------------------------------- настройки
def load_config() -> dict:
    """config.json рядом с .exe важнее встроенного — так адреса меняются без пересборки."""
    exe_dir = Path(sys.executable).parent if getattr(sys, "frozen", False) else APP_DIR
    for p in (exe_dir / "config.json", APP_DIR / "config.json"):
        if p.exists():
            return json.loads(p.read_text("utf-8"))
    raise SystemExit("config.json не найден")


def make_icon() -> QIcon:
    """Иконка приложения: app.ico (золотая пластинка). Если файла нет — рисуем запасную."""
    ico = APP_DIR / "app.ico"
    if ico.exists():
        return QIcon(str(ico))
    pm = QPixmap(64, 64)
    pm.fill(Qt.transparent)
    p = QPainter(pm)
    p.setRenderHint(QPainter.Antialiasing)
    p.setBrush(QColor("#0E0D0C"))
    p.setPen(QColor(GOLD))
    p.drawEllipse(4, 4, 56, 56)
    p.setBrush(QColor(GOLD))
    p.drawEllipse(24, 24, 16, 16)
    p.end()
    return QIcon(pm)


def rounded(pm: QPixmap, w: int, h: int, r: int = 14) -> QPixmap:
    """Обрезка картинки «по центру» до w×h со скруглёнными углами."""
    pm = pm.scaled(w, h, Qt.KeepAspectRatioByExpanding, Qt.SmoothTransformation)
    out = QPixmap(w, h)
    out.fill(Qt.transparent)
    p = QPainter(out)
    p.setRenderHint(QPainter.Antialiasing)
    path = QPainterPath()
    path.addRoundedRect(0, 0, w, h, r, r)
    p.setClipPath(path)
    p.drawPixmap((w - pm.width()) // 2, (h - pm.height()) // 2, pm)
    p.end()
    return out


# ---------------------------------------------------------------- сеть
class Net:
    """Асинхронные GET-запросы через Qt с дисковым кешем (картинки не качаются повторно)."""

    def __init__(self, cache_dir: Path):
        self.nam = QNetworkAccessManager()
        cache = QNetworkDiskCache()
        cache.setCacheDirectory(str(cache_dir))
        cache.setMaximumCacheSize(200 * 1024 * 1024)
        self.nam.setCache(cache)

    def get(self, url: str, callback, prefer_cache: bool = False):
        req = QNetworkRequest(QUrl(url))
        req.setRawHeader(b"User-Agent", UA)
        req.setAttribute(
            QNetworkRequest.Attribute.CacheLoadControlAttribute,
            QNetworkRequest.CacheLoadControl.PreferCache if prefer_cache
            else QNetworkRequest.CacheLoadControl.AlwaysNetwork)
        req.setTransferTimeout(20000)
        reply = self.nam.get(req)

        def done():
            ok = reply.error() == QNetworkReply.NetworkError.NoError
            data = bytes(reply.readAll()) if ok else None
            reply.deleteLater()
            callback(data)

        reply.finished.connect(done)


# ---------------------------------------------------------------- карточка товара
class ProductCard(QFrame):
    IMG_W, IMG_H = 190, 190

    def __init__(self, product: dict, is_new: bool, net: Net, badge_text: str):
        super().__init__()
        self.url = product["url"]
        self.setCursor(Qt.PointingHandCursor)
        self.setObjectName("card")
        self.setToolTip(product["title"])
        lay = QVBoxLayout(self)
        lay.setContentsMargins(0, 0, 0, 0)
        lay.setSpacing(8)

        self.img = QLabel()
        self.img.setFixedSize(self.IMG_W, self.IMG_H)
        self.img.setObjectName("imgph")
        self.img.setAlignment(Qt.AlignCenter)
        lay.addWidget(self.img)

        self.badge = QLabel(badge_text, self.img)
        self.badge.setObjectName("badge")
        self.badge.move(10, 10)
        self.badge.setVisible(is_new)

        title = QLabel(product["title"])
        title.setObjectName("ptitle")
        title.setWordWrap(True)
        title.setMaximumWidth(self.IMG_W)
        title.setMaximumHeight(40)
        lay.addWidget(title)

        price = product.get("price")
        lay.addWidget(QLabel(f"L$ {price:,}" if price else "L$ —", objectName="price"))
        lay.addStretch()

        if product.get("image"):
            net.get(product["image"], self._set_image, prefer_cache=True)

    def _set_image(self, data):
        if data:
            pm = QPixmap()
            if pm.loadFromData(data):
                self.img.setPixmap(rounded(pm, self.IMG_W, self.IMG_H, 12))

    def set_badge_text(self, text: str):
        self.badge.setText(text)
        self.badge.adjustSize()

    def mouseReleaseEvent(self, e):
        if e.button() == Qt.LeftButton:
            QDesktopServices.openUrl(QUrl(self.url))


# ---------------------------------------------------------------- главное окно
class MainWindow(QMainWindow):
    def __init__(self, cfg: dict):
        super().__init__()
        self.cfg = cfg
        self.settings = QSettings("MusicBoxBeats", "RadioApp")
        sys_lang = "ru" if QLocale.system().name().startswith("ru") else "en"
        self.lang = self.settings.value("lang", sys_lang)
        self.want_play = False          # пользователь хочет слушать (для автопереподключения)
        self.products: list[dict] = []
        self.new_ids: set[str] = set()
        self.cards: list[ProductCard] = []
        self.shop_updated: str | None = None
        self.last_status: dict = {}
        self.footer_key = "tray_hint"

        cache_dir = Path.home() / "AppData" / "Local" / "MusicBoxBeats" / "cache"
        cache_dir.mkdir(parents=True, exist_ok=True)
        self.net = Net(cache_dir)

        self.setWindowTitle(APP_NAME)
        self.setWindowIcon(make_icon())
        self.resize(1280, 800)
        self.setMinimumSize(1000, 700)

        self._build_player()
        self._build_ui()
        self._build_tray()
        self.retranslate()

        # Таймеры: статус эфира и обновление витрины
        self.status_timer = QTimer(self, interval=cfg["status_interval_sec"] * 1000,
                                   timeout=self.poll_status)
        self.status_timer.start()
        self.shop_timer = QTimer(self, interval=cfg["shop_refresh_min"] * 60 * 1000,
                                 timeout=self.load_shop)
        self.shop_timer.start()
        self.retry_timer = QTimer(self, singleShot=True, interval=5000, timeout=self._reconnect)

        self.poll_status()
        self.load_shop()

    # ---------- текст
    def tr_(self, key: str, **kw) -> str:
        return STRINGS[self.lang][key].format(**kw)

    # ---------- звук
    def _build_player(self):
        self.audio = QAudioOutput()
        self.audio.setVolume(float(self.settings.value("volume", 0.7)))
        self.player = QMediaPlayer()
        self.player.setAudioOutput(self.audio)
        self.player.errorOccurred.connect(self._on_error)
        self.player.mediaStatusChanged.connect(self._on_media_status)
        self.player.playbackStateChanged.connect(lambda _: self._update_play_button())

    def toggle_play(self):
        if self.player.playbackState() == QMediaPlayer.PlaybackState.PlayingState:
            self.want_play = False
            self.retry_timer.stop()
            self.player.stop()
            self.set_footer("status_stopped")
        else:
            self.want_play = True
            self._reconnect()

    def _reconnect(self):
        if not self.want_play:
            return
        # Для живого потока каждый раз задаём источник заново — так поток начинается «с эфира»
        self.player.setSource(QUrl())
        self.player.setSource(QUrl(self.cfg["stream_url"]))
        self.player.play()

    def _on_error(self, *_):
        self.set_footer("status_retry")
        if self.want_play:
            self.retry_timer.start()

    def _on_media_status(self, st):
        S = QMediaPlayer.MediaStatus
        if st in (S.LoadingMedia, S.StalledMedia, S.BufferingMedia):
            self.set_footer("status_buffer")
        elif st == S.BufferedMedia:
            self.set_footer("status_ok")
        elif st == S.EndOfMedia and self.want_play:   # сервер закрыл поток
            self._on_error()

    def set_footer(self, key: str):
        """Строка состояния хранит КЛЮЧ текста, чтобы переводиться при смене языка."""
        self.footer_key = key
        self.footer.setText(self.tr_(key))

    def set_volume(self, v: int):
        self.audio.setVolume(v / 100)
        self.settings.setValue("volume", v / 100)

    # ---------- интерфейс
    def _build_ui(self):
        root = QWidget(objectName="root")
        self.setCentralWidget(root)
        outer = QVBoxLayout(root)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.setSpacing(0)

        body = QHBoxLayout()
        body.setSpacing(0)
        outer.addLayout(body, 1)

        # --- левая колонка: радио
        left = QFrame(objectName="left")
        left.setFixedWidth(400)
        lv = QVBoxLayout(left)
        lv.setContentsMargins(32, 28, 32, 28)
        lv.setSpacing(20)

        top = QHBoxLayout()
        logo = QLabel(f'MUSICBOX<span style="color:{GOLD}"> BEATS</span>', objectName="logo")
        top.addWidget(logo)
        top.addStretch()
        # переключатель языка RU / EN
        self.lang_group = QButtonGroup(self)
        for code in ("ru", "en"):
            b = QPushButton(code.upper(), objectName="lang", checkable=True)
            b.setChecked(code == self.lang)
            b.clicked.connect(lambda _=False, c=code: self.set_lang(c))
            self.lang_group.addButton(b)
            top.addWidget(b)
        lv.addLayout(top)

        self.onair = QLabel(objectName="onair")
        lv.addWidget(self.onair, 0, Qt.AlignLeft)

        self.cover = QLabel(objectName="cover")
        self.cover.setFixedSize(336, 336)
        self.cover.setAlignment(Qt.AlignCenter)
        self.cover.setText("♪")
        lv.addWidget(self.cover)

        self.track = QLabel(objectName="track", wordWrap=True)
        self.artist = QLabel(objectName="artist", wordWrap=True)
        lv.addWidget(self.track)
        lv.addWidget(self.artist)

        ctrl = QHBoxLayout()
        ctrl.setSpacing(16)
        self.play_btn = QPushButton(objectName="play")
        self.play_btn.setFixedSize(64, 64)
        self.play_btn.setIconSize(QSize(26, 26))
        self.play_btn.clicked.connect(self.toggle_play)
        ctrl.addWidget(self.play_btn)
        self.vol = QSlider(Qt.Horizontal, objectName="vol")
        self.vol.setRange(0, 100)
        self.vol.setValue(int(self.audio.volume() * 100))
        self.vol.valueChanged.connect(self.set_volume)
        ctrl.addWidget(self.vol, 1)
        lv.addLayout(ctrl)

        self.listeners = QLabel(objectName="muted")
        lv.addWidget(self.listeners)
        lv.addStretch()
        body.addWidget(left)

        # --- правая часть: витрина
        right = QWidget()
        rv = QVBoxLayout(right)
        rv.setContentsMargins(36, 28, 36, 20)
        rv.setSpacing(20)

        head = QHBoxLayout()
        titles = QVBoxLayout()
        titles.setSpacing(4)
        titles.addWidget(QLabel("SECOND LIFE MARKETPLACE", objectName="kicker"))
        self.shop_title = QLabel(objectName="h1")
        self.shop_sub = QLabel(objectName="muted")
        titles.addWidget(self.shop_title)
        titles.addWidget(self.shop_sub)
        head.addLayout(titles)
        head.addStretch()
        self.store_btn = QPushButton(objectName="ghost")
        self.store_btn.setCursor(Qt.PointingHandCursor)
        self.store_btn.clicked.connect(lambda: QDesktopServices.openUrl(
            QUrl(f"https://marketplace.secondlife.com/stores/{self.cfg['store_id']}")))
        head.addWidget(self.store_btn, 0, Qt.AlignBottom)
        rv.addLayout(head)

        self.scroll = QScrollArea(widgetResizable=True, frameShape=QFrame.NoFrame)
        self.grid_host = QWidget(objectName="gridhost")
        self.grid = QGridLayout(self.grid_host)
        self.grid.setContentsMargins(0, 0, 0, 0)
        self.grid.setHorizontalSpacing(18)
        self.grid.setVerticalSpacing(22)
        self.grid.setAlignment(Qt.AlignTop | Qt.AlignLeft)
        self.scroll.setWidget(self.grid_host)
        rv.addWidget(self.scroll, 1)
        body.addWidget(right, 1)

        # --- нижняя строка состояния
        self.footer = QLabel(objectName="footer")
        self.footer.setFixedHeight(32)
        outer.addWidget(self.footer)

    def _update_play_button(self):
        playing = self.player.playbackState() == QMediaPlayer.PlaybackState.PlayingState
        icon = QStyle.StandardPixmap.SP_MediaPause if playing else QStyle.StandardPixmap.SP_MediaPlay
        self.play_btn.setIcon(self.style().standardIcon(icon))
        self.play_btn.setToolTip(self.tr_("stop" if playing else "play"))
        self.act_play.setText(self.tr_("tray_stop" if playing else "tray_play"))

    # ---------- язык
    def set_lang(self, code: str):
        self.lang = code
        self.settings.setValue("lang", code)
        self.retranslate()

    def retranslate(self):
        self.shop_title.setText(self.tr_("shop_title"))
        self.store_btn.setText(self.tr_("open_store"))
        self.act_show.setText(self.tr_("tray_show"))
        self.act_auto.setText(self.tr_("tray_autostart"))
        self.act_quit.setText(self.tr_("tray_quit"))
        self._update_play_button()
        self._render_status()
        self._render_shop_sub()
        for c in self.cards:
            c.set_badge_text(self.tr_("badge_new"))
        self.set_footer(self.footer_key)

    # ---------- статус эфира (myradio24 status.json)
    def poll_status(self):
        def done(data):
            if not data:
                return
            try:
                self.last_status = json.loads(data.decode("utf-8", "replace"))
            except ValueError:
                return
            self._render_status()
            img = self.last_status.get("img")
            if img and img != getattr(self, "_cover_src", None):
                self._cover_src = img
                url = img if img.startswith("http") else "https://myradio24.com/" + img.lstrip("/")
                self.net.get(url, self._set_cover, prefer_cache=True)
        self.net.get(self.cfg["status_url"], done)

    def _render_status(self):
        s = self.last_status
        online = str(s.get("online", "1")) == "1"
        self.onair.setText("●  " + self.tr_("onair" if online else "offair"))
        self.onair.setProperty("live", online)
        self.onair.style().polish(self.onair)
        artist = (s.get("artist") or "").strip()
        title = (s.get("songtitle") or "").strip()
        if not title:   # иногда есть только общее поле song = «Артист - Трек»
            title = (s.get("song") or "").strip() or self.tr_("track_unknown")
        self.track.setText(title)
        self.artist.setText(artist or "BRILLANCIA")
        n = s.get("listeners")
        self.listeners.setText(self.tr_("listeners", n=n) if n is not None else "")
        if s:
            self.tray.setToolTip(f"{APP_NAME}\n{artist} — {title}" if artist else APP_NAME)

    def _set_cover(self, data):
        pm = QPixmap()
        if data and pm.loadFromData(data):
            self.cover.setPixmap(rounded(pm, 336, 336, 16))

    # ---------- витрина
    def load_shop(self):
        if not self.products:
            self.shop_sub.setText(self.tr_("loading_shop"))
        feed = self.cfg.get("feed_url")
        if feed:   # основной режим: готовый products.json с GitHub
            self.net.get(feed, self._on_feed)
        else:      # запасной режим: разбираем страницу магазина сами
            self.net.get(store_page_url(self.cfg["store_id"]), self._on_store_html)

    def _on_feed(self, data):
        try:
            items = json.loads(data.decode("utf-8"))["products"] if data else None
        except (ValueError, KeyError):
            items = None
        self._apply_products(items)

    def _on_store_html(self, data):
        items = parse_store_page(data.decode("utf-8", "replace")) if data else None
        self._apply_products(items)

    def _apply_products(self, items):
        if not items:
            if not self.products:
                self.shop_sub.setText(self.tr_("shop_error"))
            return
        if self.cfg.get("hide_demo", True):
            items = [p for p in items if not p.get("demo")]

        # «Новое» = товар, которого не было при прошлых проверках
        seen_raw = self.settings.value("seen_ids", "")
        seen = set(filter(None, str(seen_raw).split(",")))
        ids = [p["id"] for p in items]
        if seen:
            fresh = [i for i in ids if i not in seen]
            self.new_ids |= set(fresh)
            if fresh:
                self.tray.showMessage(self.tr_("new_items_title"),
                                      self.tr_("new_items_body", n=len(fresh)),
                                      make_icon(), 8000)
        self.settings.setValue("seen_ids", ",".join(list(seen | set(ids))[-2000:]))

        self.products = items
        self.shop_updated = datetime.now().strftime("%H:%M")
        self._render_shop_sub()
        self._render_grid()

    def _render_shop_sub(self):
        if self.shop_updated:
            self.shop_sub.setText(self.tr_("updated", time=self.shop_updated,
                                           h=round(self.cfg["shop_refresh_min"] / 60)))

    def _render_grid(self):
        for c in self.cards:
            c.setParent(None)
            c.deleteLater()
        self.cards = [ProductCard(p, p["id"] in self.new_ids, self.net, self.tr_("badge_new"))
                      for p in self.products]
        self._relayout()

    def _relayout(self):
        cols = max(2, (self.scroll.viewport().width() + 18) // (ProductCard.IMG_W + 18))
        for i, c in enumerate(self.cards):
            self.grid.addWidget(c, i // cols, i % cols)

    def resizeEvent(self, e):
        super().resizeEvent(e)
        if self.cards:
            QTimer.singleShot(0, self._relayout)

    # ---------- трей
    def _build_tray(self):
        self.tray = QSystemTrayIcon(make_icon(), self)
        menu = QMenu()
        self.act_play = QAction(self, triggered=self.toggle_play)
        self.act_show = QAction(self, triggered=self.show_window)
        self.act_auto = QAction(self, checkable=True, checked=autostart_enabled(),
                                toggled=set_autostart)
        self.act_quit = QAction(self, triggered=self.quit_app)
        for a in (self.act_play, self.act_show, self.act_auto):
            menu.addAction(a)
        menu.addSeparator()
        menu.addAction(self.act_quit)
        self.tray.setContextMenu(menu)
        self.tray.activated.connect(
            lambda r: self.show_window() if r == QSystemTrayIcon.ActivationReason.Trigger else None)
        self.tray.show()

    def show_window(self):
        self.showNormal()
        self.raise_()
        self.activateWindow()

    def closeEvent(self, e):
        # Крестик не закрывает приложение, а прячет его в трей — музыка продолжает играть
        e.ignore()
        self.hide()
        if not self.settings.value("tray_told", False, type=bool):
            self.tray.showMessage(APP_NAME, self.tr_("tray_still_running"), make_icon(), 5000)
            self.settings.setValue("tray_told", True)

    def quit_app(self):
        self.player.stop()
        self.tray.hide()
        QApplication.quit()


# ---------------------------------------------------------------- автозапуск (реестр HKCU\...\Run)
RUN_KEY = r"Software\Microsoft\Windows\CurrentVersion\Run"


def autostart_enabled() -> bool:
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, RUN_KEY) as k:
            winreg.QueryValueEx(k, APP_NAME)
            return True
    except OSError:
        return False


def set_autostart(on: bool):
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, RUN_KEY, 0, winreg.KEY_SET_VALUE) as k:
            if on:
                cmd = f'"{sys.executable}"' if getattr(sys, "frozen", False) \
                    else f'"{sys.executable}" "{Path(__file__).resolve()}"'
                winreg.SetValueEx(k, APP_NAME, 0, winreg.REG_SZ, cmd + " --minimized")
            else:
                winreg.DeleteValue(k, APP_NAME)
    except OSError:
        pass


# ---------------------------------------------------------------- оформление
QSS = f"""
* {{ font-family: 'Segoe UI'; color: #F2EEE6; }}
#root, QScrollArea, #gridhost {{ background: #0E0D0C; }}
#left {{ background: #12110F; border-right: 1px solid #24211C; }}
#logo {{ font-size: 18px; font-weight: 800; letter-spacing: 1px; }}
#lang {{ background: transparent; border: 1px solid #2A2621; border-radius: 6px;
        padding: 4px 10px; font-size: 12px; font-weight: 600; color: #A89F92; }}
#lang:checked {{ background: {GOLD}; color: #0E0D0C; border-color: {GOLD}; }}
#onair {{ background: #2A2420; color: #A89F92; border-radius: 10px; padding: 3px 10px;
         font-size: 11px; font-weight: 700; }}
#onair[live="true"] {{ background: #3A1714; color: #FF8A7A; }}
#cover {{ background: #1E1B17; border: 1px solid #2E2A24; border-radius: 16px;
         font-size: 64px; color: #5E564C; }}
#track {{ font-size: 20px; font-weight: 600; }}
#artist {{ font-size: 14px; color: #A89F92; }}
#muted {{ font-size: 13px; color: #8C8377; }}
#play {{ background: {GOLD}; border: none; border-radius: 32px; }}
#play:hover {{ background: #E8C784; }}
QSlider::groove:horizontal {{ height: 4px; background: #2E2A24; border-radius: 2px; }}
QSlider::sub-page:horizontal {{ background: #E8E2D8; border-radius: 2px; }}
QSlider::handle:horizontal {{ background: #F2EEE6; width: 14px; margin: -5px 0; border-radius: 7px; }}
#kicker {{ font-size: 12px; font-weight: 700; letter-spacing: 2px; color: {GOLD}; }}
#h1 {{ font-size: 28px; font-weight: 800; }}
#ghost {{ background: transparent; border: 1px solid #4A4031; border-radius: 10px;
         padding: 11px 18px; color: #E4C27A; font-size: 14px; }}
#ghost:hover {{ border-color: {GOLD}; }}
#imgph {{ background: #1A1815; border: 1px solid #2A2621; border-radius: 12px; }}
#badge {{ background: {GOLD}; color: #0E0D0C; border-radius: 5px; padding: 2px 7px;
         font-size: 10px; font-weight: 800; }}
#ptitle {{ font-size: 13px; font-weight: 500; }}
#price {{ font-size: 14px; font-weight: 700; color: {GOLD}; }}
#footer {{ background: #141210; border-top: 1px solid #24211C; color: #7D7468;
          font-size: 12px; padding-left: 16px; }}
QScrollBar:vertical {{ background: transparent; width: 8px; }}
QScrollBar::handle:vertical {{ background: #2E2A24; border-radius: 4px; min-height: 40px; }}
QScrollBar::add-line, QScrollBar::sub-line {{ height: 0; }}
QToolTip {{ background: #1A1815; color: #F2EEE6; border: 1px solid #2E2A24; }}
"""


def main():
    app = QApplication(sys.argv)
    app.setApplicationName(APP_NAME)
    app.setQuitOnLastWindowClosed(False)   # живём в трее
    app.setStyleSheet(QSS)
    app.setFont(QFont("Segoe UI", 10))
    win = MainWindow(load_config())
    if "--minimized" not in sys.argv:
        win.show()
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
