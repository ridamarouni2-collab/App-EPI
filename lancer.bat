@echo off
chcp 65001 >nul
cd /d "%~dp0"
title Sorties de dechets - Neuwerk HSE

if not exist ".venv\Scripts\python.exe" (
  echo Premiere installation : patientez quelques minutes...
  where py >nul 2>nul && (py -m venv .venv) || (python -m venv .venv)
)
if not exist ".venv\Scripts\python.exe" (
  echo.
  echo ERREUR : Python est introuvable.
  echo Installez Python depuis python.org en cochant "Add python.exe to PATH".
  pause
  exit /b 1
)
if not exist ".venv\installe.ok" (
  ".venv\Scripts\python.exe" -m pip install -r requirements.txt
  if errorlevel 1 (
    echo.
    echo ERREUR pendant l'installation des bibliotheques. Verifiez la connexion Internet.
    pause
    exit /b 1
  )
  echo ok> ".venv\installe.ok"
)
if not exist "data\dechets.db" ".venv\Scripts\python.exe" -m scripts.init_demo

echo.
echo ============================================================
echo   Application lancee : http://localhost:8000
echo   NE FERMEZ PAS cette fenetre tant que vous utilisez l'application.
echo   Pour arreter : Ctrl + C, ou fermez la fenetre.
echo ============================================================
echo.
start "" cmd /c "timeout /t 4 >nul & start http://localhost:8000"
".venv\Scripts\python.exe" -m uvicorn app.main:app --host 0.0.0.0 --port 8000
pause
