@echo off
title Fall Flush: notes, far shot, phone photos
cd /d "%~dp0"
echo [1 of 3] Notes and the far shot
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0update-inat-notes.ps1" -Step Apply -NoPause
echo.
echo [2 of 3] Reading everything back from iNaturalist
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0update-inat-notes.ps1" -Step Pull -NoPause
echo.
echo [3 of 3] Velvet foot photos from the phone
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0get-phone-photos.ps1"
