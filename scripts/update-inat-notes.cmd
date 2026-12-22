@echo off
title iNat notes updater
cd /d "%~dp0"
if exist "inat-notes.json" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0update-inat-notes.ps1" -Step Apply -NoPause
  echo.
  echo Reading everything back from iNaturalist to check it...
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0update-inat-notes.ps1" -Step Pull
