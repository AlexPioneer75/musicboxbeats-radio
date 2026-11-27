@echo off
chcp 65001 >nul
REM Ставит Inno Setup (если нет) и собирает установщик. Лог: installer_log.txt
cd /d "%~dp0"
set LOG=%~dp0installer_log.txt
echo === %date% %time% === > "%LOG%"
call :findiscc
if not defined ISCC (
  echo Устанавливаю Inno Setup...
  echo --- winget install --- >> "%LOG%"
  winget install --id JRSoftware.InnoSetup -e --silent --accept-package-agreements --accept-source-agreements >> "%LOG%" 2>&1
  call :findiscc
)
if not defined ISCC (echo ISCC NOT FOUND >> "%LOG%" & exit /b 1)
echo ISCC: %ISCC% >> "%LOG%"
echo Собираю установщик...
"%ISCC%" installer.iss >> "%LOG%" 2>&1
echo ISCC EXIT %errorlevel% >> "%LOG%"
echo INSTALLER DONE >> "%LOG%"
exit /b 0

:findiscc
set ISCC=
for %%P in ("%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe" "%ProgramFiles%\Inno Setup 6\ISCC.exe" "%LocalAppData%\Programs\Inno Setup 6\ISCC.exe") do if exist %%P set ISCC=%%~P
exit /b 0
