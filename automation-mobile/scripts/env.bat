@echo off
rem Configuracao comum de ambiente (sem credenciais)
set "SDK=%LOCALAPPDATA%\Android\Sdk"
set "ADB=%SDK%\platform-tools\adb.exe"
if not exist "%ADB%" for /f "delims=" %%i in ('where adb 2^>nul') do set "ADB=%%i"
set "EMU=%SDK%\emulator\emulator.exe"
set "AVD=NavPro_API34"
rem Driver Intel Iris Xe tem Vulkan 1.2 (emulador exige 1.3.240): desliga Vulkan e usa OpenGL da GPU.
rem Se a tela ficar preta/instavel, troque por: -gpu swiftshader_indirect
if not defined EMU_ARGS set "EMU_ARGS=-feature -Vulkan"
set "APP_ID=br.com.dasa.hospitais.patientmonitor"
set "APK=C:\APP\APK\NavPro-5.0.4-5040000-prod-migracao-apim.apk"
if exist "%~dp0..\config\.env.local" for /f "usebackq eol=# tokens=1,* delims==" %%a in ("%~dp0..\config\.env.local") do (
  if /i "%%a"=="APK_PATH" set "APK=%%b"
  if /i "%%a"=="MAESTRO_APP_ID" set "APP_ID=%%b"
)
set "MAESTRO="
for %%p in ("C:\maestro\bin\maestro.bat" "C:\maestro\maestro\bin\maestro.bat" "%USERPROFILE%\.maestro\bin\maestro.bat") do if exist %%p if not defined MAESTRO set "MAESTRO=%%~p"
if not defined MAESTRO for /f "delims=" %%i in ('dir /s /b C:\maestro\maestro.bat 2^>nul') do if not defined MAESTRO set "MAESTRO=%%i"
set "PATH=%SDK%\platform-tools;%PATH%"
