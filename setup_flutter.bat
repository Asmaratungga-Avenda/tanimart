@echo off
setlocal
echo === Setup Flutter TaniMart ===

where flutter >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Flutter tidak ditemukan di PATH. Pastikan Flutter SDK sudah terpasang.
    exit /b 1
)

cd /d "%~dp0TokoTani_Frontend" || exit /b 1

echo Menjalankan flutter pub get...
call flutter pub get
if errorlevel 1 exit /b 1

echo Setup Flutter selesai!
