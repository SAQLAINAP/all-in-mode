@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0AllInMode.ps1" -SelfTest
pause
