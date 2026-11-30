@echo off
rem Gera (ou regenera) o relatorio HTML da ultima execucao. Opcional: caminho da execucao.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\gerar_relatorio.ps1" %1 > "%~dp0logs\gerar_relatorio.txt" 2>&1
type "%~dp0logs\gerar_relatorio.txt"
