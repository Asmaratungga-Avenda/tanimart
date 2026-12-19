@echo off
setlocal
cd /d "%~dp0TokoTani_Backend" || exit /b 1
echo Menjalankan Laravel API server di http://0.0.0.0:8000 ...
php artisan serve --host=0.0.0.0 --port=8000
