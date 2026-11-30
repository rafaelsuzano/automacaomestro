@echo off
rem Inspecao: abre a tela de login a partir do onboarding e salva a hierarquia
setlocal
call "%~dp0env.bat"
set "OUT=%~dp0..\logs"
set "LOG=%OUT%\mapear_login.txt"
echo ==== MAPEAR LOGIN %DATE% %TIME% ==== > "%LOG%"
"%ADB%" shell input tap 540 2211
timeout /t 4 /nobreak >nul
"%ADB%" shell dumpsys activity activities | findstr /i "topResumedActivity" >> "%LOG%" 2>&1
"%ADB%" shell uiautomator dump /sdcard/ui.xml >nul 2>&1
"%ADB%" pull /sdcard/ui.xml "%OUT%\ui_login.xml" >nul 2>&1
"%ADB%" exec-out screencap -p > "%OUT%\screen_login.png"
echo DONE >> "%LOG%"
