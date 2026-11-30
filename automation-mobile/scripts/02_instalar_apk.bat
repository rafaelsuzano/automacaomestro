@echo off
setlocal enabledelayedexpansion
call "%~dp0env.bat"
set "LOG=%~dp0..\logs\install.txt"
set "OUT=%~dp0..\logs"
echo ==== INSTALL %DATE% %TIME% ==== > "%LOG%"
"%ADB%" devices -l >> "%LOG%" 2>&1
"%ADB%" uninstall %APP_ID% >> "%LOG%" 2>&1
"%ADB%" install -g "%APK%" >> "%LOG%" 2>&1
"%ADB%" shell dumpsys package %APP_ID% | findstr /i "versionName versionCode" >> "%LOG%" 2>&1
"%ADB%" shell monkey -p %APP_ID% -c android.intent.category.LAUNCHER 1 >nul 2>&1
for %%s in (3 8 15) do (
  timeout /t 5 /nobreak >nul
  "%ADB%" shell dumpsys activity activities | findstr /i "topResumedActivity" >> "%LOG%" 2>&1
  "%ADB%" shell uiautomator dump /sdcard/ui.xml >nul 2>&1
  "%ADB%" pull /sdcard/ui.xml "%OUT%\ui_inst_%%s.xml" >nul 2>&1
  "%ADB%" exec-out screencap -p > "%OUT%\screen_inst_%%s.png"
)
echo DONE >> "%LOG%"
