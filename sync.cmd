@echo off
setlocal
rem Sync the current branch with GitHub: add all changes, commit, pull, push.
cd /d "%~dp0"
for /f "delims=" %%b in ('git rev-parse --abbrev-ref HEAD') do set "BRANCH=%%b"
echo.
echo === Syncing branch: %BRANCH% ===
echo.
if /i "%BRANCH%"=="main" (
  echo WARNING: you are on main. New work should be done on a branch - run start-work.cmd.
  set "ANS="
  set /p ANS=Continue on main anyway? [y/N]: 
)
if /i "%BRANCH%"=="main" if /i not "%ANS%"=="y" goto cancel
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
git ls-remote --exit-code --heads origin %BRANCH% >nul 2>&1
if errorlevel 1 goto push
git pull --rebase origin %BRANCH%
if errorlevel 1 goto fail
:push
git push -u origin %BRANCH%
if errorlevel 1 goto fail
echo.
echo === Done: branch %BRANCH% is on GitHub ===
pause
exit /b 0
:cancel
echo Cancelled.
pause
exit /b 1
:fail
echo.
echo === Something went wrong. Copy the messages above and send them to Claude. ===
pause
exit /b 1
