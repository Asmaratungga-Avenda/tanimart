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

:: Validasi versi PHP minimal 8.3 (sesuai composer.json)
php -r "echo PHP_VERSION;" > "%TEMP%\tanimart_php_ver.txt" 2>nul
set /p PHP_VER=< "%TEMP%\tanimart_php_ver.txt"
del "%TEMP%\tanimart_php_ver.txt" 2>nul

if not defined PHP_VER (
    echo [ERROR] Gagal mendeteksi versi PHP.
    exit /b 1
)

for /f "tokens=1 delims=." %%a in ("%PHP_VER%") do set "PHP_MAJOR=%%a"
for /f "tokens=2 delims=." %%a in ("%PHP_VER%") do set "PHP_MINOR=%%a"

if %PHP_MAJOR% LSS 8 (
    echo [ERROR] PHP versi terlalu rendah (%PHP_VER%). Diperlukan PHP 8.3+.
    exit /b 1
)
if %PHP_MAJOR% EQU 8 (
    if %PHP_MINOR% LSS 3 (
        echo [ERROR] PHP versi terlalu rendah (%PHP_VER%). Diperlukan PHP 8.3+.
        exit /b 1
    )
)
echo [OK] PHP versi %PHP_VER% terdeteksi.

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
