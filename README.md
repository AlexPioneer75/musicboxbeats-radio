# MusicBox Beats Radio — приложения для Windows и Android

Радио `myradio24.org/brillancia` + витрина новинок магазина **BRILLANCIA** (Second Life Marketplace).
Интерфейс на русском и английском (переключатель RU / EN, выбор запоминается).

```
mbb/
├── feed/          общий разбор маркетплейса → products.json
├── windows/       приложение Windows 10/11 (Python + PySide6)
├── android/       приложение Android 8+ (Kotlin + Media3)
└── .github/workflows/
    ├── feed.yml       обновление витрины каждые 3 часа
    └── android.yml    сборка APK в облаке
```

---

## 1. Windows — запуск и сборка

**Нужно:** Python install manager с python.org (команда `py`). Проверено на Python 3.15 + PySide6 6.12.

### Быстрый запуск (проверить, что всё работает)
```bat
cd mbb\windows
py -m pip install -r requirements.txt
py app.py
```

### Сборка .exe
Запустить `windows\build.bat` двойным щелчком. Готовая программа: `windows\dist\MusicBoxBeatsRadio\MusicBoxBeatsRadio.exe`.

### Установщик (Setup.exe для раздачи)
Запустить `windows\make_installer.bat` — сам поставит Inno Setup (через winget) и соберёт
`windows\installer\MusicBoxBeatsRadio-Setup-1.0.0.exe`.

### Что внутри
| Функция | Как работает |
|---|---|
| Поток | `stream_url` из `config.json`, при обрыве переподключается через 5 с |
| «Сейчас играет», обложка, слушатели | `status.json` myradio24, раз в 15 с (чаще нельзя — могут заблокировать IP) |
| Витрина | `feed_url`, а если пусто — приложение само разбирает страницу магазина |
| «НОВОЕ» + уведомление Windows | товар, которого не было при прошлой проверке |
| Трей | крестик прячет окно, музыка играет; меню: Слушать/Стоп, Автозапуск, Выход |

`config.json` лежит рядом с .exe — адреса можно менять без пересборки.

---

## 2. Android — получить APK без Android Studio

1. Создать репозиторий на GitHub (можно приватный) и загрузить туда всю папку `mbb`.
2. Вкладка **Actions** → «Сборка Android APK» → **Run workflow**.
3. Через ~5 минут: открыть запуск → внизу **Artifacts** → скачать `MusicBoxBeatsRadio-apk`.
4. Скинуть `app-debug.apk` на телефон и установить (разрешить установку из неизвестных источников).

Альтернатива: открыть папку `android` в Android Studio → Run.

**Умеет:** фоновое воспроизведение с уведомлением и кнопками на экране блокировки, пауза при звонке и
при отключении наушников, трек/обложка/слушатели, витрина 2×N, «Поделиться», RU / EN.

### Для Google Play (позже)
Нужна release-сборка с ключом подписи (`.aab`) и аккаунт разработчика Google Play. Когда дойдём — настрою
подпись в `android.yml` через секреты GitHub.

---

## 3. Автообновление витрины (рекомендуется)

Без этого шага каждое приложение само читает маркетплейс — работает, но если Linden поменяет вёрстку,
сломаются все установленные копии. С этим шагом правится только `feed/sl_parser.py`.

1. В том же GitHub-репозитории: **Actions** → «Обновление витрины BRILLANCIA» → **Run workflow**.
   Появится файл `feed/products.json`, дальше он обновляется сам каждые 3 часа.
2. Ссылка на файл:
   `https://raw.githubusercontent.com/<ваш-логин>/<репозиторий>/main/feed/products.json`
   (репозиторий должен быть **публичным**, иначе ссылка не откроется у слушателей).
3. Вставить ссылку:
   - Windows: `windows/config.json` → `"feed_url"`
   - Android: `android/app/src/main/java/life/musicboxbeats/radio/Config.kt` → `FEED_URL`

Если Second Life не пускает запросы с серверов GitHub (бывает защита от ботов) — запускать
`python feed/build_feed.py` на своём ПК через Планировщик задач Windows и пушить файл.

---

## Что поменять под себя
- **Иконка:** Windows — `make_icon()` в `app.py` (или `--icon app.ico` в `build.bat`);
  Android — Android Studio → правый клик по `res` → New → Image Asset.
- **Тексты:** `windows/i18n.py` и объект `Strings` в `Config.kt`.
- **Цвета:** константа `GOLD` и `QSS` в `app.py`; палитра вверху `MainActivity.kt`.
