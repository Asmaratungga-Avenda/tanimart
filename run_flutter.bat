@echo off
setlocal
cd /d "%~dp0TokoTani_Frontend" || exit /b 1
echo Menjalankan TaniMart Flutter...
flutter run
