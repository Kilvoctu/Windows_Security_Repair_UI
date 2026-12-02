@echo off
rem Launches the Repair UI with the right PowerShell flags (STA + policy bypass).
rem The script itself self-elevates via UAC on start.
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0DefenderUI.ps1"
