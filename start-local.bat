@echo off
cd /d "%~dp0"
where node >nul 2>nul || (echo Install Node.js 22 or newer first: https://nodejs.org & pause & exit /b 1)
node tools\local.mjs %*
pause
