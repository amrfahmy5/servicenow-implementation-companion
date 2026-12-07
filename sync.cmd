@echo off
setlocal
rem Sync this skill repo with GitHub: add all changes, commit, pull, push.
rem Works from wherever the repo folder is, because it runs in its own folder.
cd /d "%~dp0"
echo.
echo === Syncing servicenow-implementation-companion ===
echo.
git status --short
git add -A
git diff --cached --quiet
if %errorlevel%==0 (
  echo No local changes to commit.
  goto pull
)
set "MSG="
set /p MSG=Commit message [Enter = "Update skill"]: 
if not defined MSG set "MSG=Update skill"
git commit -m "%MSG%"
if errorlevel 1 goto fail
:pull
git pull --rebase
if errorlevel 1 goto fail
git push
if errorlevel 1 goto fail
echo.
echo === Done: GitHub is up to date ===
pause
exit /b 0
:fail
echo.
echo === Something went wrong. Copy the messages above and send them to Claude. ===
pause
exit /b 1
