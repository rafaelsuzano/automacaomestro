@echo off
rem Uso:  run_tests.bat                  -> todos os cenarios
rem       run_tests.bat 01_login         -> um cenario
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\run_tests.ps1" %*
pause
