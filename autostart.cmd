@echo off
rem Start the LifeLog server when you sign in to Windows:  autostart.cmd install | uninstall | status
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0autostart.ps1" %*
if errorlevel 1 pause
