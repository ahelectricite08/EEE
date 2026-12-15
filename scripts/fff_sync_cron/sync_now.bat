@echo off
chcp 65001 >nul
title DVCR — Sync FFF
cd /d "%~dp0"

echo.
echo  ========================================
echo   DVCR — Synchronisation FFF
echo  ========================================
echo.
echo  Lancement en cours… (30 s à 2 min)
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0run.ps1"
set "EXITCODE=%ERRORLEVEL%"

echo.
if "%EXITCODE%"=="0" (
  echo  ========================================
  echo   OK — Sync FFF terminée avec succès.
  echo  ========================================
) else (
  echo  ========================================
  echo   ÉCHEC — Sync FFF code %EXITCODE%.
  echo   Vérifier le log dans scripts\fff_sync_cron\logs\
  echo   et le SA : %%USERPROFILE%%\.dvcr\firebase-adminsdk.json
  echo  ========================================
)

echo.
echo  Fermeture dans 4 secondes…
timeout /t 4 /nobreak >nul
exit /b %EXITCODE%
