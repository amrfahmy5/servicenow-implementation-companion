@echo off
setlocal
rem Start new work: update main, then create and publish a new branch from it.
cd /d "%~dp0"
set "DIRTY="
for /f %%i in ('git status --porcelain') do set "DIRTY=1"
if defined DIRTY (
  echo You have uncommitted changes. Run sync.cmd first.
  goto fail
)
set "NAME="
set /p NAME=Branch name, no spaces (e.g. itsm-module): 
if not defined NAME goto fail
git checkout main
if errorlevel 1 goto fail
git pull --rebase origin main
if errorlevel 1 goto fail
git checkout -b feature/%NAME%
if errorlevel 1 goto fail
git push -u origin feature/%NAME%
if errorlevel 1 goto fail
echo.
echo === You are now on branch feature/%NAME% - edit files, then run sync.cmd ===
pause
exit /b 0
:fail
echo.
echo === Not started. Copy any messages above and send them to Claude. ===
pause
exit /b 1
