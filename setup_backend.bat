@echo off
setlocal
echo === Setup Backend TaniMart ===

where php >nul 2>nul
if errorlevel 1 (
    echo [ERROR] PHP tidak ditemukan di PATH. Pastikan PHP 8.3+ sudah terpasang.
    exit /b 1
)

where composer >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Composer tidak ditemukan di PATH. Pastikan Composer sudah terpasang.
    exit /b 1
)

cd /d "%~dp0TokoTani_Backend" || exit /b 1

echo Menjalankan composer install...
call composer install
if errorlevel 1 exit /b 1

if not exist ".env" (
    echo Membuat .env dari .env.example...
    copy ".env.example" ".env" >nul
    call php artisan key:generate
) else (
    echo File .env sudah ada, tidak ditimpa.
)

call php artisan storage:link
echo.
echo Setup backend selesai! Silakan lengkapi .env lalu jalankan: php artisan migrate --seed
