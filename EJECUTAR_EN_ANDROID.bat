@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0PREPARAR_ANDROID.ps1"
if errorlevel 1 (echo ERROR: revisa el mensaje anterior. & pause & exit /b 1)
echo Para iniciar: flutter devices y flutter run -d ID_DEL_DISPOSITIVO
pause
