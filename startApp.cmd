@echo off
rem Start LifeLog on Windows. Double-click this file, or run it from a terminal. See startApp.ps1.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0startApp.ps1" %*
if errorlevel 1 pause
