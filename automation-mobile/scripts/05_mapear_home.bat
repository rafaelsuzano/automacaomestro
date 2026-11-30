@echo off
rem Inspecao: salva hierarquia/screenshot da tela atual (nao digita nada)
setlocal
call "%~dp0env.bat"
set "OUT=%~dp0..\logs"
"%ADB%" shell dumpsys activity activities | findstr /i "topResumedActivity" > "%OUT%\mapear_home.txt" 2>&1
"%ADB%" shell dumpsys package %APP_ID% | findstr /i "versionName" >> "%OUT%\mapear_home.txt" 2>&1
"%ADB%" shell uiautomator dump /sdcard/ui.xml >nul 2>&1
"%ADB%" pull /sdcard/ui.xml "%OUT%\ui_home.xml" >nul 2>&1
"%ADB%" exec-out screencap -p > "%OUT%\screen_home.png"
echo DONE>> "%OUT%\mapear_home.txt"
