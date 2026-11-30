@echo off
rem Inspecao: avanca o onboarding por swipe e salva hierarquia/screenshot de cada tela
setlocal enabledelayedexpansion
call "%~dp0env.bat"
set "OUT=%~dp0..\logs"
set "LOG=%OUT%\mapear.txt"
echo ==== MAPEAR %DATE% %TIME% ==== > "%LOG%"
for %%s in (1 2 3) do (
  "%ADB%" shell input swipe 900 1200 150 1200 300
  timeout /t 3 /nobreak >nul
  "%ADB%" shell dumpsys activity activities | findstr /i "topResumedActivity" >> "%LOG%" 2>&1
  "%ADB%" shell uiautomator dump /sdcard/ui.xml >nul 2>&1
  "%ADB%" pull /sdcard/ui.xml "%OUT%\ui_map_%%s.xml" >nul 2>&1
  "%ADB%" exec-out screencap -p > "%OUT%\screen_map_%%s.png"
)
echo DONE >> "%LOG%"
