@echo off
rem Release the current branch: bump version, update changelog, merge into main, tag, push, build zip.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\release.ps1"
pause
