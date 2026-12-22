@echo off
title iNat notes updater
cd /d "%~dp0"
if exist "inat-notes.json" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0update-inat-notes.ps1" -Step Apply
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0update-inat-notes.ps1" -Step Pull
)
