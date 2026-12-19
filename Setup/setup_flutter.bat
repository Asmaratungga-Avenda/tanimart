@echo off
setlocal
echo === Setup Flutter TaniMart ===

where flutter >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Flutter tidak ditemukan di PATH. Pastikan Flutter SDK sudah terpasang.
    exit /b 1
)

:: Validasi versi Flutter minimal 3.24 (sesuai SETUP_LOCAL.md)
flutter --version > "%TEMP%\tanimart_flutter_ver.txt" 2>nul
set /p FLUTTER_LINE=< "%TEMP%\tanimart_flutter_ver.txt"
del "%TEMP%\tanimart_flutter_ver.txt" 2>nul

echo %FLUTTER_LINE% | findstr /i "Flutter" >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Gagal mendeteksi versi Flutter.
    exit /b 1
)

for /f "tokens=2 delims= " %%a in ("%FLUTTER_LINE%") do set "FLUTTER_FULL=%%a"
for /f "tokens=1 delims=." %%a in ("%FLUTTER_FULL%") do set "FLUTTER_MAJOR=%%a"
for /f "tokens=2 delims=." %%a in ("%FLUTTER_FULL%") do set "FLUTTER_MINOR=%%a"

if %FLUTTER_MAJOR% LSS 3 (
    echo [ERROR] Flutter versi terlalu rendah (%FLUTTER_FULL%). Diperlukan Flutter 3.24+.
    exit /b 1
)
if %FLUTTER_MAJOR% EQU 3 (
    if %FLUTTER_MINOR% LSS 24 (
        echo [ERROR] Flutter versi terlalu rendah (%FLUTTER_FULL%). Diperlukan Flutter 3.24+.
        exit /b 1
    )
)
echo [OK] Flutter versi %FLUTTER_FULL% terdeteksi.

:: Validasi Dart SDK minimal 3.12.2 (sesuai pubspec.yaml environment.sdk)
where dart >nul 2>nul
if errorlevel 1 (
    echo [PERINGATAN] Dart tidak ditemukan terpisah di PATH. Lewati pengecekan Dart SDK.
) else (
    dart --version > "%TEMP%\tanimart_dart_ver.txt" 2>nul
    set /p DART_LINE=< "%TEMP%\tanimart_dart_ver.txt"
    del "%TEMP%\tanimart_dart_ver.txt" 2>nul

    echo %DART_LINE% | findstr /i "Dart SDK" >nul 2>&1
    if errorlevel 1 (
        echo [PERINGATAN] Gagal mendeteksi versi Dart SDK.
    ) else (
        for /f "tokens=3 delims= " %%a in ("%DART_LINE%") do set "DART_FULL=%%a"
        if not defined DART_FULL (
            echo [PERINGATAN] Gagal mem-parsing versi Dart SDK.
        ) else (
            for /f "tokens=1 delims=." %%a in ("%DART_FULL%") do set "DART_MAJOR=%%a"
            for /f "tokens=2 delims=." %%a in ("%DART_FULL%") do set "DART_MINOR=%%a"

            if %DART_MAJOR% LSS 3 (
                echo [ERROR] Dart SDK versi terlalu rendah (%DART_FULL%). Diperlukan Dart 3.12.2+.
                exit /b 1
            )
            if %DART_MAJOR% EQU 3 (
                if %DART_MINOR% LSS 12 (
                    echo [ERROR] Dart SDK versi terlalu rendah (%DART_FULL%). Diperlukan Dart 3.12.2+.
                    exit /b 1
                )
            )
            echo [OK] Dart SDK versi %DART_FULL% terdeteksi.
        )
    )
)

cd /d "%~dp0TokoTani_Frontend" || exit /b 1

echo Menjalankan flutter pub get...
call flutter pub get
if errorlevel 1 exit /b 1

echo Setup Flutter selesai!
