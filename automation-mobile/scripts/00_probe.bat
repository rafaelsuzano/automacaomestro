@echo off
setlocal
set LOG=%~dp0..\logs\probe.txt
echo ==== PROBE %DATE% %TIME% ==== > "%LOG%"
echo USERPROFILE=%USERPROFILE% >> "%LOG%"
echo ANDROID_HOME=%ANDROID_HOME% ANDROID_SDK_ROOT=%ANDROID_SDK_ROOT% >> "%LOG%"
echo JAVA_HOME=%JAVA_HOME% >> "%LOG%"
echo --- where >> "%LOG%"
where adb >> "%LOG%" 2>&1
where emulator >> "%LOG%" 2>&1
where maestro >> "%LOG%" 2>&1
where java >> "%LOG%" 2>&1
echo --- sdk dirs >> "%LOG%"
dir /b "%LOCALAPPDATA%\Android\Sdk" >> "%LOG%" 2>&1
dir /b "%LOCALAPPDATA%\Android\Sdk\system-images" >> "%LOG%" 2>&1
dir /b "%USERPROFILE%\.maestro" >> "%LOG%" 2>&1
dir /b "%USERPROFILE%\.maestro\bin" >> "%LOG%" 2>&1
dir /b "%USERPROFILE%\.android\avd" >> "%LOG%" 2>&1
echo --- java >> "%LOG%"
java -version >> "%LOG%" 2>&1
echo --- adb devices >> "%LOG%"
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" devices -l >> "%LOG%" 2>&1
adb devices -l >> "%LOG%" 2>&1
echo --- avds >> "%LOG%"
"%LOCALAPPDATA%\Android\Sdk\emulator\emulator.exe" -list-avds >> "%LOG%" 2>&1
echo --- maestro >> "%LOG%"
call "%USERPROFILE%\.maestro\bin\maestro.bat" --version >> "%LOG%" 2>&1
call maestro --version >> "%LOG%" 2>&1
echo DONE >> "%LOG%"
