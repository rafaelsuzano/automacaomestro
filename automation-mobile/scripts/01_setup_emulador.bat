@echo off
setlocal enabledelayedexpansion
call "%~dp0env.bat"
set "LOG=%~dp0..\logs\setup.txt"
echo ==== SETUP %DATE% %TIME% ==== > "%LOG%"
echo MAESTRO=%MAESTRO% >> "%LOG%"
dir /s /b C:\maestro\*.bat >> "%LOG%" 2>&1
"%ADB%" devices | find "emulator-" >nul
if errorlevel 1 (
  echo Iniciando emulador %AVD% >> "%LOG%"
  start "emulador" "%EMU%" -avd %AVD% -no-snapshot-save %EMU_ARGS%
)
"%ADB%" wait-for-device >> "%LOG%" 2>&1
set /a n=0
:boot
for /f "delims=" %%b in ('"%ADB%" shell getprop sys.boot_completed 2^>nul') do set BOOT=%%b
if "!BOOT!"=="1" goto booted
set /a n+=1
if !n! gtr 90 (echo TIMEOUT boot >> "%LOG%" & goto end)
timeout /t 2 /nobreak >nul
goto boot
:booted
echo boot ok >> "%LOG%"
"%ADB%" devices -l >> "%LOG%" 2>&1
"%ADB%" shell getprop ro.build.version.release >> "%LOG%" 2>&1
"%ADB%" shell getprop ro.product.cpu.abi >> "%LOG%" 2>&1
echo --- install >> "%LOG%"
"%ADB%" install -r -g "%APK%" >> "%LOG%" 2>&1
"%ADB%" shell pm list packages %APP_ID% >> "%LOG%" 2>&1
echo --- launch >> "%LOG%"
"%ADB%" shell monkey -p %APP_ID% -c android.intent.category.LAUNCHER 1 >> "%LOG%" 2>&1
timeout /t 12 /nobreak >nul
"%ADB%" shell dumpsys activity activities | findstr /i "mResumedActivity topResumedActivity" >> "%LOG%" 2>&1
"%ADB%" shell uiautomator dump /sdcard/ui.xml >> "%LOG%" 2>&1
"%ADB%" pull /sdcard/ui.xml "%~dp0..\logs\ui_01.xml" >> "%LOG%" 2>&1
"%ADB%" exec-out screencap -p > "%~dp0..\logs\screen_01.png"
:end
echo DONE >> "%LOG%"
