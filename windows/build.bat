@echo off
chcp 65001 >nul
REM Сборка MusicBoxBeatsRadio.exe → dist\MusicBoxBeatsRadio\. Лог: build_log.txt
cd /d "%~dp0"
set LOG=%~dp0build_log.txt
set PY=py
where py >nul 2>&1 || set PY=python
echo === %date% %time% === > "%LOG%"
REM Закрываем запущенную сборку, иначе Windows не даст перезаписать .exe
taskkill /im MusicBoxBeatsRadio.exe /f >nul 2>&1
timeout /t 2 /nobreak >nul
echo Ставлю PyInstaller...
%PY% -m pip install -r requirements.txt pyinstaller >> "%LOG%" 2>&1
echo Собираю, 1-3 минуты...
%PY% -m PyInstaller --noconfirm --clean --windowed --name MusicBoxBeatsRadio --icon app.ico ^
  --paths ..\feed --hidden-import sl_parser ^
  --exclude-module PySide6.QtWebEngineCore --exclude-module PySide6.QtWebEngineWidgets ^
  --exclude-module PySide6.QtPdf --exclude-module PySide6.Qt3DCore --exclude-module PySide6.QtQuick ^
  --exclude-module PySide6.QtQml --exclude-module tkinter ^
  --add-data "config.json;." --add-data "app.ico;." app.py >> "%LOG%" 2>&1
echo PYINSTALLER EXIT %errorlevel% >> "%LOG%"
copy /Y config.json dist\MusicBoxBeatsRadio\config.json >> "%LOG%" 2>&1
echo BUILD DONE >> "%LOG%"
echo Готово: dist\MusicBoxBeatsRadio\MusicBoxBeatsRadio.exe
