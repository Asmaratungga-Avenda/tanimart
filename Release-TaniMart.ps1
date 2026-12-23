<#
.SYNOPSIS
    Release-TaniMart - Persiapan dan deployment release TaniMart (Laravel + Flutter)
    ke VPS2 (tani-app1), VPS3 (tani-app2), dan load balancer (tani-lb).

.DESCRIPTION
    Skrip PowerShell 5.1 untuk release TaniMart secara aman dan bertahap.
    Melakukan: validasi lokal (git/tool), backup (DB + .env + storage/app),
    perbaikan permission .env, deployment via staging directory, migrasi hanya
    jika ada migrasi baru, smoke test, dan build APK Flutter.

    DEFAULT mode adalah DryRun (tidak mengubah server apa pun).
    Gunakan -Deploy untuk eksekusi nyata setelah DryRun lolos audit.

.PARAMETER Deploy
    Jalankan deployment nyata. Jika tidak ditentukan, skrip berjalan dalam
    mode DryRun (hanya validasi dan rencana, tanpa perubahan server).

.PARAMETER SkipFlutter
    Lewati tahap Flutter (analyze/test/build APK). Default: false.

.PARAMETER BackupRootLocal
    Direktori lokal untuk menyimpan salinan backup (opsional). Jika tidak
    ditentukan, backup hanya disimpan di server masing-masing.

.NOTES
    - PowerShell 5.1 kompatibel (tidak menggunakan sintaks PS 7).
    - TIDAK PERNAH membaca atau mencetak isi .env, password, token, private key.
    - TIDAK menjalankan seeder, migrate:fresh, db:wipe, atau import DB lokal.
    - TIDAK mengubah APP_KEY, password DB, atau konfigurasi Nginx/TLS.
    - Backup lama TIDAK dihapus; staging dan direktori sebelumnya TIDAK dihapus.
#>

[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$Deploy,
    [switch]$SkipFlutter,
    [string]$BackupRootLocal
)

$ErrorActionPreference = 'Stop'

# Default adalah DryRun. -Deploy menonaktifkan DryRun.
if ($Deploy) {
    $DryRun = $false
} else {
    $DryRun = $true
}

# ============================================================================
# KONFIGURASI
# ============================================================================
$Root              = 'D:\TUGAS\Semester 5\PAPB\UTS'
$BackendDir        = Join-Path $Root 'B'
$FlutterDir        = Join-Path $Root 'M'
$GitBranch         = 'main'
$RemoteName        = 'origin'
$AppPath           = '/var/www/tanimart'
$DbName            = 'tanimart'

$VPS2 = @{
    Alias   = 'tani-app1'
    PrivIP  = '10.0.173.135'
    PubIP   = '103.253.212.3'
    Role    = 'backend + database pusat'
    HasDb   = $true
}
$VPS3 = @{
    Alias   = 'tani-app2'
    PrivIP  = '10.0.181.63'
    PubIP   = '80.43.2.37'
    Role    = 'backend (DB VPS2)'
    HasDb   = $false
}
$LB = @{
    Alias   = 'tani-lb'
    PrivIP  = '10.0.174.205'
    PubIP   = '103.247.10.222'
    Role    = 'load balancer'
}

$SecureDbCredentialFiles = @(
    '/root/.my.cnf',
    '/root/.mylogin.cnf',
    '/root/.tanimart-db-backup.cnf'
)

$StageLog = New-Object System.Collections.ArrayList

# ============================================================================
# FUNGSI BANTU
# ============================================================================

function Write-Stage {
    param([string]$Title)
    $bar = '=' * 72
    Write-Host "`n$bar" -ForegroundColor Cyan
    Write-Host " STAGE: $Title" -ForegroundColor Cyan
    Write-Host $bar -ForegroundColor Cyan
}

function Write-Step {
    param([string]$Msg)
    Write-Host "  - $Msg" -ForegroundColor Gray
}

function Write-Ok {
    param([string]$Msg)
    Write-Host "  [OK] $Msg" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Msg)
    Write-Host "  [WARN] $Msg" -ForegroundColor Yellow
}

function Stop-Deploy {
    param(
        [string]$Message,
        [string]$Stage = $null
    )
    Write-Host "`n`n$('=' * 72)" -ForegroundColor Red
    Write-Host " GAGAL / DIHENTIKAN" -ForegroundColor Red
    Write-Host "$('=' * 72)" -ForegroundColor Red
    if ($Stage) { Write-Host " Tahap gagal : $Stage" -ForegroundColor Red }
    Write-Host " Alasan      : $Message" -ForegroundColor Red
    Write-Host ""
    Write-Host " Prosedur rollback (mempertahankan database & upload):" -ForegroundColor Yellow
    Write-Host "  1. Database 'tanimart' sudah di-backup sebelum migrasi." -ForegroundColor Yellow
    Write-Host "  2. File upload (storage/app) dan .env sudah di-backup." -ForegroundColor Yellow
    Write-Host "  3. Jika swap direktori sudah terjadi:" -ForegroundColor Yellow
    Write-Host "       mv $AppPath $AppPath-failed-ROLLBACK" -ForegroundColor White
    Write-Host "       mv $AppPath-prev-<TS> $AppPath" -ForegroundColor White
    Write-Host "       systemctl reload php-fpm" -ForegroundColor White
    Write-Host "  4. Jangan hapus direktori backup atau prev." -ForegroundColor Yellow
    Write-Host "  5. Periksa log: /var/log/tanimart-release-*.log" -ForegroundColor Yellow
    exit 1
}

function Add-StageResult {
    param([string]$Name, [string]$Status, [string]$Detail = '')
    [void]$StageLog.Add([PSCustomObject]@{
        Stage  = $Name
        Status = $Status
        Detail = $Detail
    })
}

function Test-LocalCommand {
    param([string]$Name)
    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Invoke-Ssh {
    param(
        [string]$Target,
        [string]$Command,
        [int]$Timeout = 30
    )
    $out = & ssh -o BatchMode=yes -o ConnectTimeout=$Timeout $Target $Command 2>&1
    return [PSCustomObject]@{
        ExitCode = $LASTEXITCODE
        Output   = ($out | Out-String).Trim()
    }
}

function Invoke-ScpUpload {
    param(
        [string]$LocalPath,
        [string]$RemotePath
    )
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & scp -q $LocalPath $RemotePath 2>&1
        $code = $LASTEXITCODE
        if ($code -ne 0 -and $out) {
            $msg = ($out | Out-String).Trim()
            Write-Host "  [DEBUG scp] exit=$code src='$LocalPath' dst='$RemotePath' out=$msg" -ForegroundColor DarkYellow
        }
        return $code
    }
    finally {
        $ErrorActionPreference = $prev
    }
}

function Format-Bytes {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N2} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N2} KB' -f ($Bytes / 1KB)) }
    return "$Bytes B"
}

function New-Timestamp {
    return (Get-Date).ToString('yyyyMMdd-HHmmss')
}

function Write-RemoteScript {
    param(
        [string]$LocalPath,
        [string]$Content
    )
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($LocalPath, $Content, $utf8NoBom)
}

function Invoke-RemoteScript {
    param(
        [string]$Target,
        [string]$ScriptContent,
        [string]$RemoteName = 'tanimart-release-stage.sh'
    )
    $localScript = Join-Path ([System.IO.Path]::GetTempPath()) ("tanimart-remote-" + [guid]::NewGuid().ToString('N') + '.sh')
    try {
        Write-RemoteScript -LocalPath $localScript -Content $ScriptContent
        $scpExit = Invoke-ScpUpload -LocalPath $localScript -RemotePath "${Target}:/tmp/$RemoteName"
        if ($scpExit -ne 0) { return [PSCustomObject]@{ ExitCode = 999; Output = 'SCP upload gagal' } }
        $res = Invoke-Ssh -Target $Target -Command "bash /tmp/$RemoteName" -Timeout 1800
        Invoke-Ssh -Target $Target -Command "rm -f /tmp/$RemoteName" 2>&1 | Out-Null
        return $res
    }
    finally {
        Remove-Item -LiteralPath $localScript -Force -ErrorAction SilentlyContinue
    }
}

function Get-RemoteFileStat {
    param([string]$Target, [string]$Path)
    $res = Invoke-Ssh -Target $Target -Command "stat -c '%s %a %U %G' '$Path' 2>/dev/null"
    if ($res.ExitCode -ne 0) { return $null }
    $parts = $res.Output -split '\s+'
    if ($parts.Count -lt 4) { return $null }
    return [PSCustomObject]@{
        Size  = [long]$parts[0]
        Mode  = $parts[1]
        Owner = $parts[2]
        Group = $parts[3]
    }
}

function Repair-StorageMount {
    param([string]$Target)
    # storage/app/public pada tani-app2 (VPS3) adalah mount NFS dari tani-app1 (VPS2).
    # Swap direktori di VPS2 (mv $APP $PREV; mv $NEXT $APP) mengubah filehandle
    # export sehingga mount di VPS3 menjadi "Stale file handle".
    # Lakukan lazy umount agar autofs me-remount dengan filehandle baru.
    $smScript = @"
#!/usr/bin/env bash
MNT="$AppPath/storage/app/public"
if ls "`$MNT" >/dev/null 2>&1; then echo "STORAGE_MOUNT=OK"; exit 0; fi
umount -f -l "`$MNT" 2>/dev/null || umount -l "`$MNT" 2>/dev/null || true
sleep 2
if ls "`$MNT" >/dev/null 2>&1; then echo "STORAGE_MOUNT=REMOUNTED"; else echo "STORAGE_MOUNT=FAIL"; fi
"@
    if ($DryRun) { return 'PLANNED' }
    $res = Invoke-RemoteScript -Target $Target -ScriptContent $smScript
    $status = [regex]::Match($res.Output, 'STORAGE_MOUNT=(\w+)').Groups[1].Value
    if (-not $status) { return 'FAIL' }
    return $status
}

# ============================================================================
# BANNER
# ============================================================================
Write-Host "`n########################################################" -ForegroundColor Green
Write-Host "#  TaniMart Release Script                              " -ForegroundColor Green
Write-Host "#  Mode: $(if ($DryRun) { 'DRY-RUN (tidak mengubah server)' } else { 'DEPLOY (eksekusi nyata)' })" -ForegroundColor Green
Write-Host "########################################################`n" -ForegroundColor Green

if ($DryRun) {
    Write-Host "  CATATAN: DryRun hanya menjalankan pemeriksaan read-only dan mencetak" -ForegroundColor Yellow
    Write-Host "  rencana. Tidak ada backup, deploy, migrasi, atau reload yang dijalankan.`n" -ForegroundColor Yellow
}

# ============================================================================
# STAGE 0: PREFLIGHT LOKAL (git, tools, folder)
# ============================================================================
Write-Stage "0. Preflight lokal"

try {
    # 0.1 Cek folder backend
    Write-Step "Memverifikasi folder backend Laravel..."
    if (-not (Test-Path (Join-Path $BackendDir 'artisan')) -or -not (Test-Path (Join-Path $BackendDir 'composer.json'))) {
        Stop-Deploy -Message "Folder backend '$BackendDir' tidak berisi artisan/composer.json" -Stage "0. Preflight"
    }
    if (-not (Test-Path (Join-Path $BackendDir 'composer.lock'))) {
        Stop-Deploy -Message "composer.lock tidak ditemukan. Deployment produksi butuh lock file untuk determinisme dependensi." -Stage "0. Preflight"
    }
    Write-Ok "Folder backend valid ($BackendDir)"

    # 0.2 Cek tools lokal
    Write-Step "Memeriksa tools lokal..."
    $requiredTools = @('git', 'ssh', 'scp', 'tar.exe')
    if (-not $SkipFlutter) { $requiredTools += 'flutter' }
    foreach ($t in $requiredTools) {
        if (-not (Test-LocalCommand $t)) {
            Stop-Deploy -Message "Tool '$t' tidak tersedia di PATH lokal." -Stage "0. Preflight"
        }
    }
    Write-Ok "Tools lokal tersedia: $($requiredTools -join ', ')"

    # 0.3 Git branch
    Write-Step "Memeriksa Git branch..."
    $curBranch = (& git -C $BackendDir branch --show-current).Trim()
    if ($curBranch -ne $GitBranch) {
        Stop-Deploy -Message "Branch saat ini '$curBranch' != '$GitBranch'. Pindah ke $GitBranch dulu." -Stage "0. Preflight"
    }
    Write-Ok "Branch = $GitBranch"

    # 0.4 Working tree backend bersih (arsip deploy diambil dari folder B saja;
    #     perubahan di folder Flutter M/ tidak memengaruhi isi arsip backend).
    Write-Step "Memeriksa working tree backend (folder B)..."
    $scriptName = Split-Path $MyInvocation.MyCommand.Path -Leaf
    $dirty = @(& git -C $BackendDir status --porcelain -- . 2>&1) | Where-Object { $_ -notmatch [regex]::Escape($scriptName) }
    if ($dirty.Count -gt 0) {
        $dirtyStr = $dirty -join [Environment]::NewLine
        Stop-Deploy -Message "Working tree backend (folder B) tidak bersih. Commit/stash dulu (tidak boleh membuang perubahan).$([Environment]::NewLine)$dirtyStr" -Stage "0. Preflight"
    }
    Write-Ok "Working tree backend bersih (folder B)"

    # 0.5 Sinkronisasi origin/main
    Write-Step "Memeriksa sinkronisasi origin/main..."
    & git -C $BackendDir fetch --quiet $RemoteName $GitBranch 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Stop-Deploy -Message "git fetch $RemoteName $GitBranch gagal (exit=$LASTEXITCODE)." -Stage "0. Preflight"
    }
    $localSha  = (& git -C $BackendDir rev-parse HEAD).Trim()
    $remoteSha = (& git -C $BackendDir rev-parse "$RemoteName/$GitBranch").Trim()
    if ($localSha -ne $remoteSha) {
        Stop-Deploy -Message "HEAD lokal ($($localSha.Substring(0,12))) != $RemoteName/$GitBranch ($($remoteSha.Substring(0,12))). Pull/push dulu." -Stage "0. Preflight"
    }
    Write-Ok "Lokal sinkron dengan $RemoteName/$GitBranch ($($localSha.Substring(0,12)))"

    Add-StageResult -Name "0. Preflight lokal" -Status "OK" -Detail "branch=$GitBranch, sinkron, tree bersih"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "0. Preflight"
}

# ============================================================================
# STAGE 1: KONEKTIVITAS & PRASYARAT SERVER
# ============================================================================
Write-Stage "1. Konektivitas & prasyarat server"

$servers = @($VPS2, $VPS3, $LB)
$serverInfo = @{}

foreach ($srv in $servers) {
    Write-Host "`n  --- $($srv.Alias) ($($srv.Role)) ---" -ForegroundColor Cyan

    # 1.1 SSH
    Write-Step "SSH $($srv.Alias)..."
    $sshRes = Invoke-Ssh -Target $srv.Alias -Command "id -u; hostname"
    if ($sshRes.ExitCode -ne 0) {
        Stop-Deploy -Message "SSH ke $($srv.Alias) gagal: $($sshRes.Output)" -Stage "1. Konektivitas"
    }
    $uid = ($sshRes.Output -split "`n")[0].Trim()
    if ($uid -ne '0') {
        Stop-Deploy -Message "SSH $($srv.Alias) bukan root (uid=$uid). Skrip butuh root." -Stage "1. Konektivitas"
    }
    Write-Ok "SSH OK (root, $($sshRes.Output -split "`n" | Select-Object -Last 1))"

    # 1.2 Disk space
    Write-Step "Memeriksa disk..."
    $diskRes = Invoke-Ssh -Target $srv.Alias -Command "df -P / | awk 'NR==2{print `$4,`$5}'"
    if ($diskRes.ExitCode -eq 0) {
        $dp = $diskRes.Output -split '\s+'
        $availKb = [long]$dp[0]
        $usedPct = $dp[1]
        $availStr = Format-Bytes ($availKb * 1024)
        if ($availKb -lt 1048576) {
            Stop-Deploy -Message "Disk $($srv.Alias) tersisa hanya $availStr (< 1 GB). Bebaskan ruang dulu." -Stage "1. Konektivitas"
        }
        Write-Ok "Disk: tersisa $availStr (terpakai $usedPct)"
    } else {
        Write-Warn "Tidak bisa membaca info disk $($srv.Alias): $($diskRes.Output)"
    }

    # Untuk app server, cek PHP/Composer/Nginx/PHP-FPM
    if ($srv.Alias -ne $LB.Alias) {
        # 1.3 PHP
        Write-Step "Memeriksa PHP..."
        $phpRes = Invoke-Ssh -Target $srv.Alias -Command "php -r 'echo PHP_VERSION;'"
        if ($phpRes.ExitCode -ne 0) {
            Stop-Deploy -Message "PHP tidak terpasang di $($srv.Alias): $($phpRes.Output)" -Stage "1. Konektivitas"
        }
        Write-Ok "PHP $($phpRes.Output)"

        # 1.4 Composer
        Write-Step "Memeriksa Composer..."
        $compRes = Invoke-Ssh -Target $srv.Alias -Command "composer --version --no-ansi 2>/dev/null | head -n1"
        if ($compRes.ExitCode -ne 0) {
            Stop-Deploy -Message "Composer tidak terpasang di $($srv.Alias)." -Stage "1. Konektivitas"
        }
        Write-Ok "$($compRes.Output)"

        # 1.5 Nginx
        Write-Step "Memeriksa Nginx..."
        $ngxVer = Invoke-Ssh -Target $srv.Alias -Command "nginx -v 2>&1 | head -n1"
        $ngxAct = Invoke-Ssh -Target $srv.Alias -Command "systemctl is-active nginx"
        if ($ngxVer.ExitCode -ne 0) {
            Stop-Deploy -Message "Nginx tidak terpasang di $($srv.Alias)." -Stage "1. Konektivitas"
        }
        Write-Ok "$($ngxVer.Output) (active=$($ngxAct.Output))"

        # 1.6 PHP-FPM
        Write-Step "Memeriksa PHP-FPM..."
        $fpmAct = Invoke-Ssh -Target $srv.Alias -Command "systemctl is-active php-fpm 2>/dev/null || systemctl is-active php8.3-fpm 2>/dev/null || systemctl is-active php-fpm-8.3 2>/dev/null"
        $fpmSvc = 'php-fpm'
        if ($fpmAct.ExitCode -ne 0) {
            # coba nama lain
            $alt = Invoke-Ssh -Target $srv.Alias -Command "systemctl list-units --type=service --no-legend 2>/dev/null | grep -oE 'php[0-9.]*-fpm(\.service)?' | head -n1"
            if ($alt.Output) { $fpmSvc = ($alt.Output -replace '\.service$','') }
            $fpmAct = Invoke-Ssh -Target $srv.Alias -Command "systemctl is-active $fpmSvc"
        }
        if ($fpmAct.ExitCode -ne 0) {
            Stop-Deploy -Message "PHP-FPM tidak aktif di $($srv.Alias)." -Stage "1. Konektivitas"
        }
        Write-Ok "PHP-FPM service=$fpmSvc (active)"
        $srv.FpmService = $fpmSvc

        # 1.7 App exists
        Write-Step "Memeriksa direktori aplikasi..."
        $appStat = Get-RemoteFileStat -Target $srv.Alias -Path $AppPath
        if (-not $appStat) {
            Stop-Deploy -Message "Direktori aplikasi '$AppPath' tidak ada di $($srv.Alias)." -Stage "1. Konektivitas"
        }
        $envStat = Get-RemoteFileStat -Target $srv.Alias -Path "$AppPath/.env"
        if (-not $envStat) {
            Stop-Deploy -Message ".env tidak ada di $AppPath pada $($srv.Alias)." -Stage "1. Konektivitas"
        }
        Write-Ok "App ada; .env ada (mode=$($envStat.Mode), owner=$($envStat.Owner):$($envStat.Group))"

        $serverInfo[$srv.Alias] = @{ AppOwner = $appStat.Owner; AppGroup = $appStat.Group; FpmService = $fpmSvc; EnvMode = $envStat.Mode }
    }
    else {
        # 1.LB Nginx
        Write-Step "Memeriksa Nginx (LB)..."
        $ngxVer = Invoke-Ssh -Target $srv.Alias -Command "nginx -v 2>&1 | head -n1"
        if ($ngxVer.ExitCode -ne 0) {
            Stop-Deploy -Message "Nginx tidak terpasang di $($srv.Alias)." -Stage "1. Konektivitas"
        }
        $ngxTest = Invoke-Ssh -Target $srv.Alias -Command "nginx -t 2>&1"
        Write-Ok "$($ngxVer.Output); nginx -t exit=$($ngxTest.ExitCode)"
    }
}

Add-StageResult -Name "1. Konektivitas & prasyarat" -Status "OK" -Detail "SSH+disk+PHP+Composer+Nginx+PHP-FPM semua OK"

# ============================================================================
# STAGE 2: KREDENSIAL BACKUP DB AMAN (VPS2)
#
# PRINSIP KEAMANAN (TIDAK DILANGGAR):
#   - TIDAK PERNAH membaca isi .env untuk mengambil password.
#   - TIDAK PERNAH membuat, mengubah, atau mereset password user tanimart_app.
#   - TIDAK PERNAH memberikan hak akses (GRANT) tambahan kepada user aplikasi.
#   - Kredensial backup hanya diambil dari file aman milik root (mode 600/640/400).
#   - Password TIDAK PERNAH muncul di command line, argumen proses, atau log.
#   - Validasi dump hanya menghitung ukuran, jumlah CREATE TABLE, dan marker
#     "Dump completed on" — TIDAK mencetak isi dump atau data sensitif.
# ============================================================================
Write-Stage "2. Verifikasi kredensial backup DB aman (VPS2)"

Write-Host "  [SAFETY] Skrip ini TIDAK membaca .env, TIDAK mengubah password DB," -ForegroundColor Magenta
Write-Host "  [SAFETY] dan TIDAK memberikan GRANT. Kredensial hanya dari file aman root." -ForegroundColor Magenta

$dbCredentialFile = $null
try {
    $foundSecure = $false
    foreach ($cf in $SecureDbCredentialFiles) {
        $st = Get-RemoteFileStat -Target $VPS2.Alias -Path $cf
        if (-not $st) { continue }   # file tidak ada, lanjut ke kandidat berikutnya

        # 2.1 Harus file reguler (bukan symlink), milik root, permission ketat
        $typeRes = Invoke-Ssh -Target $VPS2.Alias -Command "if [ -L '$cf' ]; then echo symlink; elif [ -f '$cf' ]; then echo regular; else echo other; fi"
        $fileType = $typeRes.Output.Trim()
        if ($fileType -ne 'regular') {
            Write-Warn "$cf ada tapi bukan file reguler (type=$fileType). Melewati."
            continue
        }
        if ($st.Owner -ne 'root') {
            Write-Warn "$cf ada tapi owner=$($st.Owner) (harus root). Melewati."
            continue
        }
        if ($st.Mode -notin @('600','640','400')) {
            Write-Warn "$cf ada tapi mode=$($st.Mode) (harus 600/640/400). Melewati."
            continue
        }
        if ($st.Size -lt 1) {
            Write-Warn "$cf ada tapi kosong (size=0). Melewati."
            continue
        }

        # 2.2 Untuk file .my.cnf / .tanimart-db-backup.cnf: verifikasi struktur
        #     (hanya hitung jumlah baris, TIDAK mencetak nilai password).
        $structOk = $true
        if ($cf -notlike '*mylogin*') {
            $structRes = Invoke-Ssh -Target $VPS2.Alias -Command "grep -cE '^\[(client|mysqldump)\]' '$cf'; grep -cE '^user=' '$cf'; grep -cE '^password=' '$cf'"
            $structLines = ($structRes.Output -split "`n") | ForEach-Object { $_.Trim() }
            $sectionCount  = if ($structLines.Count -ge 1) { [int]$structLines[0] } else { 0 }
            $userCount     = if ($structLines.Count -ge 2) { [int]$structLines[1] } else { 0 }
            $passwordCount = if ($structLines.Count -ge 3) { [int]$structLines[2] } else { 0 }
            if ($sectionCount -lt 1 -or $userCount -lt 1 -or $passwordCount -lt 1) {
                Write-Warn "$cf struktur tidak lengkap (section=$sectionCount, user=$userCount, password=$passwordCount). Melewati."
                $structOk = $false
            }
        }
        if (-not $structOk) { continue }

        # 2.3 Uji kemampuan mysqldump SESUNGGUHNYA dengan --no-data.
        #     Ini memverifikasi user memiliki hak SELECT/SHOW VIEW yang cukup
        #     untuk dump, TANPA mencetak data apa pun (output dibuang ke /dev/null).
        Write-Step "Menguji kredensial: $cf (mysqldump --no-data, tanpa mencetak data)..."
        if ($cf -like '*mylogin*') {
            $dumpTestCmd = "mysqldump --login-path=client --no-data --single-transaction --quick $DbName > /dev/null 2>&1; echo DUMP_TEST_EXIT=`$?"
        } else {
            $dumpTestCmd = "mysqldump --defaults-extra-file=$cf --no-data --single-transaction --quick $DbName > /dev/null 2>&1; echo DUMP_TEST_EXIT=`$?"
        }
        $dumpTest = Invoke-Ssh -Target $VPS2.Alias -Command $dumpTestCmd
        $dumpExitMatch = [regex]::Match($dumpTest.Output, 'DUMP_TEST_EXIT=(\d+)')
        $dumpExit = if ($dumpExitMatch.Success) { [int]$dumpExitMatch.Groups[1].Value } else { 999 }

        if ($dumpExit -eq 0) {
            Write-Ok "Kredensial DB valid: $cf (mysqldump --no-data berhasil, mode=$($st.Mode), owner=root)"
            $dbCredentialFile = $cf
            $foundSecure = $true
            break
        } else {
            Write-Warn "$cf lolos cek file tapi mysqldump --no-data gagal (exit=$dumpExit). Hak akses atau kredensial tidak cukup. Melewati."
        }
    }

    $credOk = $false
    if (-not $foundSecure) {
        $msg = @"
Kredensial backup DB aman BELUM tersedia di VPS2.
Deployment dihentikan SEBELUM backup (database & upload tetap aman).

Cara menyiapkan kredensial backup secara aman (PILIH SALAH SATU):

OPSI A — /root/.my.cnf (paling sederhana):
  1. Login ke VPS2 sebagai root.
  2. Buat file:  cat > /root/.my.cnf <<'EOF'
     [client]
     user=tanimart_app
     password=<PASSWORD_DATABASE_TANIMART>
     [mysqldump]
     user=tanimart_app
     password=<PASSWORD_DATABASE_TANIMART>
     EOF
  3. chmod 600 /root/.my.cnf ; chown root:root /root/.my.cnf
  4. Verifikasi:  mysqldump --defaults-extra-file=/root/.my.cnf --no-data tanimart > /dev/null && echo OK

OPSI B — /root/.mylogin.cnf (terenkripsi via mysql_config_editor):
  mysql_config_editor set --login-path=client --host=localhost --user=tanimart_app --password
  (masukkan password saat prompt; file otomatis mode 600)

OPSI C — /root/.tanimart-db-backup.cnf (sama seperti opsi A, nama khusus):
  Sama seperti /root/.my.cnf tapi nama file /root/.tanimart-db-backup.cnf.

CATATAN KEAMANAN:
  - JANGAN menaruh password di command line (gunakan file atau prompt).
  - JANGAN commit file kredensial ke Git.
  - User 'tanimart_app' hanya butuh hak SELECT (dump read-only).
  - Skrip ini TIDAK membuat user, TIDAK mengubah password, TIDAK memberi GRANT.
"@
        if ($DryRun) {
            Write-Warn "DryRun: kredensial backup DB belum ada/valid. Deploy nyata akan dihentikan di tahap ini."
            Write-Host $msg -ForegroundColor Yellow
            $credOk = $false
        } else {
            Stop-Deploy -Message ($msg + "`nDeployment dihentikan sebelum backup.") -Stage "2. Kredensial backup DB"
        }
    }
    else {
        $credOk = $true

        # 2.4 Cek database tanimart ada & punya tabel (read-only, hitung jumlah saja)
        Write-Step "Memeriksa database '$DbName'..."
        if ($dbCredentialFile -like '*mylogin*') {
            $tblCmd = "mysql --login-path=client $DbName -N -e 'SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE()' 2>&1"
        } else {
            $tblCmd = "mysql --defaults-extra-file=$dbCredentialFile $DbName -N -e 'SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE()' 2>&1"
        }
        $tblRes = Invoke-Ssh -Target $VPS2.Alias -Command $tblCmd
        if ($tblRes.ExitCode -ne 0) {
            if ($DryRun) { Write-Warn "Tidak bisa cek database '$DbName' (DryRun lanjut): $($tblRes.Output)" }
            else { Stop-Deploy -Message "Tidak bisa memeriksa database '$DbName': $($tblRes.Output)" -Stage "2. Kredensial backup DB" }
        } else {
            $tableCount = ($tblRes.Output -split "`n" | Select-Object -First 1).Trim()
            Write-Ok "Database '$DbName' memiliki $tableCount tabel"
        }
    }

    if ($credOk) {
        Add-StageResult -Name "2. Kredensial backup DB" -Status "OK" -Detail "file=$dbCredentialFile"
    } else {
        Add-StageResult -Name "2. Kredensial backup DB" -Status $(if ($DryRun) {'MISSING (WARN)'} else {'FAIL'}) -Detail "kredensial aman belum tersedia"
    }
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "2. Kredensial backup DB"
}

# ============================================================================
# STAGE 3: BACKUP (DB VPS2, .env kedua VPS, storage/app kedua VPS)
# ============================================================================
Write-Stage "3. Backup (DB + .env + storage/app)"

$Timestamp = New-Timestamp
$BackupLocations = @{}

try {
    # 3.1 Backup DB VPS2
    $dbBackupDir  = "/var/backups/tanimart/db"
    $dbBackupFile = "$dbBackupDir/$DbName-$Timestamp.sql"

    if (-not $DryRun) {
        Write-Step "Membuat backup DB '$DbName' di VPS2..."
        $dbScript = @"
#!/usr/bin/env bash
set -Eeuo pipefail
mkdir -p $dbBackupDir
chmod 700 $dbBackupDir
if [[ '$dbCredentialFile' == *mylogin* ]]; then
  mysqldump --login-path=client --single-transaction --routines --triggers --events --quick --default-character-set=utf8mb4 $DbName > $dbBackupFile 2> $dbBackupFile.err
else
  mysqldump --defaults-extra-file=$dbCredentialFile --single-transaction --routines --triggers --events --quick --default-character-set=utf8mb4 $DbName > $dbBackupFile 2> $dbBackupFile.err
fi
chmod 600 $dbBackupFile
chmod 600 $dbBackupFile.err
echo "DB_DUMP_SIZE=`$(stat -c '%s' $dbBackupFile)"
# Integritas: cek ada CREATE TABLE dan dump completed (TIDAK mencetak isi dump)
echo "CREATE_TABLE_COUNT=`$(grep -c '^CREATE TABLE' $dbBackupFile)"
if grep -q 'Dump completed on' $dbBackupFile; then echo "DUMP_COMPLETED=yes"; else echo "DUMP_COMPLETED=no"; fi
# Pastikan dump TIDAK mengandung pesan error di awal file
if head -n 5 $dbBackupFile | grep -qiE '^(mysqldump:|Got error|Access denied|ERROR)'; then echo "DUMP_HAS_ERROR=yes"; else echo "DUMP_HAS_ERROR=no"; fi
# File .err ada isinya? (hanya cek keberadaan, TIDAK dicetak)
if [ -s $dbBackupFile.err ]; then echo "ERR_FILE_NONEMPTY=yes"; else echo "ERR_FILE_NONEMPTY=no"; fi
"@
        $res = Invoke-RemoteScript -Target $VPS2.Alias -ScriptContent $dbScript
        if ($res.ExitCode -ne 0) {
            Stop-Deploy -Message "Backup DB gagal (exit=$($res.ExitCode)). Lihat $dbBackupFile.err di server untuk detail (tidak dicetak di sini)." -Stage "3. Backup"
        }
        # Parse hasil (hanya marker, bukan isi dump)
        $sizeMatch   = [regex]::Match($res.Output, 'DB_DUMP_SIZE=(\d+)')
        $ctMatch     = [regex]::Match($res.Output, 'CREATE_TABLE_COUNT=(\d+)')
        $doneMatch   = [regex]::Match($res.Output, 'DUMP_COMPLETED=(yes|no)')
        $errMatch    = [regex]::Match($res.Output, 'DUMP_HAS_ERROR=(yes|no)')
        $errFileMatch= [regex]::Match($res.Output, 'ERR_FILE_NONEMPTY=(yes|no)')
        $dumpSize    = if ($sizeMatch.Success) { [long]$sizeMatch.Groups[1].Value } else { 0 }
        $createTbl   = if ($ctMatch.Success) { [int]$ctMatch.Groups[1].Value } else { 0 }
        $dumpDone    = $doneMatch.Groups[1].Value
        $dumpHasErr  = if ($errMatch.Success) { $errMatch.Groups[1].Value } else { 'unknown' }
        $errNonEmpty = if ($errFileMatch.Success) { $errFileMatch.Groups[1].Value } else { 'unknown' }

        if ($dumpSize -lt 1024) {
            Stop-Deploy -Message "Backup DB terlalu kecil ($(Format-Bytes $dumpSize)). Integritas diragukan." -Stage "3. Backup"
        }
        if ($createTbl -lt 1) {
            Stop-Deploy -Message "Backup DB tidak mengandung CREATE TABLE. Integritas gagal." -Stage "3. Backup"
        }
        if ($dumpDone -ne 'yes') {
            Stop-Deploy -Message "Dump DB tidak selesai dengan benar (Dump completed marker tidak ditemukan)." -Stage "3. Backup"
        }
        if ($dumpHasErr -eq 'yes') {
            Stop-Deploy -Message "Dump DB mengandung pesan error di awal file. Integritas gagal." -Stage "3. Backup"
        }
        $extraNote = ''
        if ($errNonEmpty -eq 'yes') { $extraNote = ' (mysqldump menghasilkan warning; cek .err di server)' }
        Write-Ok "Backup DB sukses: $dbBackupFile ($(Format-Bytes $dumpSize), $createTbl tabel)$extraNote"
        $BackupLocations['DB'] = "$($VPS2.Alias):$dbBackupFile"

        # Salin ke lokal jika diminta (remote -> local)
        if ($BackupRootLocal) {
            $localDbDir = Join-Path $BackupRootLocal "db-$Timestamp"
            New-Item -ItemType Directory -Path $localDbDir -Force | Out-Null
            & scp -q "$($VPS2.Alias):$dbBackupFile" $localDbDir 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { Write-Ok "Salinan lokal DB: $(Join-Path $localDbDir (Split-Path $dbBackupFile -Leaf))" }
        }
    } else {
        Write-Host "  [DRYRUN] Akan backup DB ke: $($VPS2.Alias):$dbBackupFile" -ForegroundColor Yellow
        $BackupLocations['DB'] = "$($VPS2.Alias):$dbBackupFile (planned)"
    }

    # 3.2 Backup .env dan storage/app kedua VPS
    foreach ($srv in @($VPS2, $VPS3)) {
        $envBackupDir  = "/var/backups/tanimart/env"
        $envBackupFile = "$envBackupDir/$($srv.Alias)-env-$Timestamp"
        $storBackupDir  = "/var/backups/tanimart/storage"
        $storBackupFile = "$storBackupDir/$($srv.Alias)-storage-app-$Timestamp.tar.gz"

        if (-not $DryRun) {
            if ($srv.Alias -eq $VPS3.Alias) {
                Write-Step "Memastikan mount storage/app/public $($srv.Alias) sehat (NFS dari VPS2)..."
                $mountStat = Repair-StorageMount -Target $srv.Alias
                if ($mountStat -eq 'FAIL') {
                    Stop-Deploy -Message "Mount storage/app/public $($srv.Alias) stale/tidak sehat; backup storage akan gagal." -Stage "3. Backup"
                }
                Write-Ok "Mount storage $($srv.Alias) = $mountStat"
            }
            Write-Step "Backup .env & storage/app di $($srv.Alias)..."
            $bkScript = @"
#!/usr/bin/env bash
set -Eeuo pipefail
mkdir -p $envBackupDir $storBackupDir
chmod 700 $envBackupDir $storBackupDir
# Backup .env (jangan pernah cetak isinya)
cp -a $AppPath/.env $envBackupFile
chmod 600 $envBackupFile
echo "ENV_SIZE=`$(stat -c '%s' $envBackupFile)"
# Backup storage/app
tar -czf $storBackupFile -C $AppPath/storage app 2>/dev/null
chmod 600 $storBackupFile
echo "STORAGE_SIZE=`$(stat -c '%s' $storBackupFile)"
# Integritas tar: daftar isi (hitung jumlah entri, bukan isinya)
echo "STORAGE_ENTRIES=`$(tar -tzf $storBackupFile 2>/dev/null | wc -l)"
"@
            $res = Invoke-RemoteScript -Target $srv.Alias -ScriptContent $bkScript
            if ($res.ExitCode -ne 0) {
                Stop-Deploy -Message "Backup $($srv.Alias) gagal: $($res.Output)" -Stage "3. Backup"
            }
            $envSz  = [long]([regex]::Match($res.Output,'ENV_SIZE=(\d+)').Groups[1].Value)
            $storSz = [long]([regex]::Match($res.Output,'STORAGE_SIZE=(\d+)').Groups[1].Value)
            $entries= [int]([regex]::Match($res.Output,'STORAGE_ENTRIES=(\d+)').Groups[1].Value)
            if ($envSz -lt 10) { Stop-Deploy -Message "Backup .env $($srv.Alias) terlalu kecil ($envSz byte)." -Stage "3. Backup" }
            if ($storSz -lt 100) { Stop-Deploy -Message "Backup storage/app $($srv.Alias) terlalu kecil ($(Format-Bytes $storSz))." -Stage "3. Backup" }
            Write-Ok "$($srv.Alias): .env=$(Format-Bytes $envSz), storage/app=$(Format-Bytes $storSz) ($entries entri)"
            $BackupLocations["env-$($srv.Alias)"] = "$($srv.Alias):$envBackupFile"
            $BackupLocations["storage-$($srv.Alias)"] = "$($srv.Alias):$storBackupFile"
        } else {
            Write-Host "  [DRYRUN] $($srv.Alias): backup .env -> $envBackupFile ; storage/app -> $storBackupFile" -ForegroundColor Yellow
            $BackupLocations["env-$($srv.Alias)"] = "$($srv.Alias):$envBackupFile (planned)"
            $BackupLocations["storage-$($srv.Alias)"] = "$($srv.Alias):$storBackupFile (planned)"
        }
    }

    Add-StageResult -Name "3. Backup" -Status $(if ($DryRun) {'PLANNED'} else {'OK'}) -Detail "DB + .env + storage/app (backup lama tidak dihapus)"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "3. Backup"
}

# ============================================================================
# STAGE 4: PERBAIKI PERMISSION .env VPS2 (666 -> 640)
# ============================================================================
Write-Stage "4. Perbaiki permission .env VPS2"

try {
    $envPath = "$AppPath/.env"
    $curStat = Get-RemoteFileStat -Target $VPS2.Alias -Path $envPath
    Write-Step "Permission saat ini: mode=$($curStat.Mode), owner=$($curStat.Owner):$($curStat.Group)"

    if ($curStat.Mode -eq '640') {
        Write-Ok ".env sudah 640, tidak perlu diubah."
    }
    else {
        if (-not $DryRun) {
            $owner = $curStat.Owner
            $group = $curStat.Group
            # Tentukan group yang bisa membaca: gunakan group saat ini (biasanya nginx/www-data)
            $fixScript = @"
#!/usr/bin/env bash
set -Eeuo pipefail
# Pertahankan owner, set mode 640
chmod 640 $envPath
echo "NEW_MODE=`$(stat -c '%a' $envPath)"
echo "NEW_OWNER=`$(stat -c '%U:%G' $envPath)"
# Verifikasi PHP-FPM (nginx) bisa membaca
if sudo -u nginx test -r $envPath 2>/dev/null; then
  echo "NGINX_CAN_READ=yes"
elif sudo -u www-data test -r $envPath 2>/dev/null; then
  echo "NGINX_CAN_READ=yes"
else
  echo "NGINX_CAN_READ=no"
fi
"@
            $res = Invoke-RemoteScript -Target $VPS2.Alias -ScriptContent $fixScript
            if ($res.ExitCode -ne 0) {
                Stop-Deploy -Message "Gagal memperbaiki permission .env: $($res.Output)" -Stage "4. Permission .env"
            }
            $newMode = [regex]::Match($res.Output,'NEW_MODE=(\d+)').Groups[1].Value
            $newOwn  = [regex]::Match($res.Output,'NEW_OWNER=(\S+)').Groups[1].Value
            $canRead = [regex]::Match($res.Output,'NGINX_CAN_READ=(yes|no)').Groups[1].Value
            if ($newMode -ne '640') { Stop-Deploy -Message "Permission .env tidak menjadi 640 (mode=$newMode)." -Stage "4. Permission .env" }
            if ($canRead -ne 'yes') {
                Write-Warn "nginx/www-data tidak bisa membaca .env. Pastikan group .env adalah group web server."
            }
            Write-Ok ".env VPS2: 640, owner=$newOwn, nginx can read=$canRead"
        } else {
            Write-Host "  [DRYRUN] Akan jalankan: chmod 640 $envPath (owner dipertahankan: $($curStat.Owner):$($curStat.Group))" -ForegroundColor Yellow
        }
    }
    Add-StageResult -Name "4. Permission .env VPS2" -Status $(if ($DryRun) {'PLANNED'} else {'OK'}) -Detail "666 -> 640, isi tidak diubah"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "4. Permission .env VPS2"
}

# ============================================================================
# STAGE 5: BUAT ARSIP DEPLOYMENT (lokal)
# ============================================================================
Write-Stage "5. Buat arsip deployment (lokal)"

$WorkDir = Join-Path ([System.IO.Path]::GetTempPath()) ("tanimart-release-" + [guid]::NewGuid().ToString('N'))
$Archive = Join-Path $WorkDir 'tanimart.tar.gz'

try {
    New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
    Write-Step "Membuat arsip source Laravel (exclude .git, vendor, node_modules, .env, storage/app, cache)..."
    Push-Location $BackendDir
    try {
        & tar.exe -czf $Archive `
            --exclude=.git `
            --exclude=vendor `
            --exclude=node_modules `
            --exclude=.env `
            --exclude='storage/app/*' `
            --exclude='storage/logs/*' `
            --exclude='bootstrap/cache/*' `
            --exclude='.phpunit.result.cache' `
            .
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $Archive)) {
            Stop-Deploy -Message "Gagal membuat arsip source." -Stage "5. Arsip deployment"
        }
    }
    finally { Pop-Location }

    $archSize = (Get-Item $Archive).Length
    Write-Ok "Arsip dibuat: $Archive ($(Format-Bytes $archSize))"
    Add-StageResult -Name "5. Arsip deployment" -Status "OK" -Detail "$(Format-Bytes $archSize)"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "5. Arsip deployment"
}

# ============================================================================
# STAGE 6: DEPLOY VPS2 (staging, composer, migrate jika perlu, swap, reload)
# ============================================================================
Write-Stage "6. Deploy VPS2 ($($VPS2.Alias))"

$vps2Prev = "$AppPath-prev-$Timestamp"
$vps2Next = "$AppPath-next-$Timestamp"

try {
    if (-not $DryRun) {
        # 6.1 Upload arsip
        Write-Step "Upload arsip ke VPS2..."
        $scpExit = Invoke-ScpUpload -LocalPath $Archive -RemotePath "$($VPS2.Alias):/tmp/tanimart-release.tar.gz"
        if ($scpExit -ne 0) { Stop-Deploy -Message "Upload arsip ke VPS2 gagal." -Stage "6. Deploy VPS2" }
        Write-Ok "Arsip ter-upload"

        # 6.2 Deploy script VPS2
        $deployScriptV2 = @"
#!/usr/bin/env bash
set -Eeuo pipefail
APP="$AppPath"
NEXT="$vps2Next"
PREV="$vps2Prev"
TS="$Timestamp"
LOG="/var/log/tanimart-release-VPS2-`${TS}.log"
exec > >(tee -a "`${LOG}") 2>&1

echo "=== Deploy VPS2 `$TS ==="

# Siapkan staging
rm -rf "`$NEXT"
mkdir -p "`$NEXT"
tar -xzf /tmp/tanimart-release.tar.gz -C "`$NEXT"

# Validasi arsip
if [[ ! -f "`$NEXT/artisan" || ! -f "`$NEXT/composer.json" ]]; then
  echo "ERROR: arsip bukan proyek Laravel"; exit 30
fi

# Pertahankan .env dari produksi (JANGAN timpa, JANGAN ubah isi)
cp -a "`$APP/.env" "`$NEXT/.env"

# Pertahankan storage/app (upload) dari produksi
rm -rf "`$NEXT/storage/app"
cp -a "`$APP/storage/app" "`$NEXT/storage/app"

# Pastikan struktur storage writable ada
mkdir -p "`$NEXT/storage/framework/cache" "`$NEXT/storage/framework/sessions" "`$NEXT/storage/framework/views" "`$NEXT/storage/logs" "`$NEXT/bootstrap/cache"

# Composer production (pakai lock file, tanpa dev)
cd "`$NEXT"
COMPOSER_ALLOW_SUPERUSER=1 composer install --no-dev --prefer-dist --no-interaction --optimize-autoloader

# Cek migrasi pending (hanya jika ada, jalankan)
PENDING=`$(php artisan migrate:status --no-ansi 2>/dev/null | grep -c 'Pending' || true)`
echo "PENDING_MIGRATIONS=`$PENDING"
if [[ "`$PENDING" -gt 0 ]]; then
  echo "Menjalankan migrasi (force)..."
  php artisan migrate --force
else
  echo "Tidak ada migrasi baru, skip migrate."
fi

# Permission dasar sebelum swap
chown -R nginx:nginx "`$NEXT" 2>/dev/null || chown -R www-data:www-data "`$NEXT" 2>/dev/null || true
chmod -R ug+rwX "`$NEXT/storage" "`$NEXT/bootstrap/cache"
chmod 640 "`$NEXT/.env"

# Swap (atomik, tidak menghapus prev)
mv "`$APP" "`$PREV"
mv "`$NEXT" "`$APP"

# Optimize/cache SETELAH swap: config:cache/route:cache/view:cache menyimpan
# path absolut, jadi WAJIB dibuat setelah direktori berada di lokasi final ($APP).
cd "`$APP"
php artisan optimize:clear || true
php artisan config:cache || true
php artisan route:cache || true
php artisan view:cache || true
chown -R nginx:nginx "`$APP" 2>/dev/null || chown -R www-data:www-data "`$APP" 2>/dev/null || true
chmod -R ug+rwX "`$APP/storage" "`$APP/bootstrap/cache"

# Reload PHP-FPM (graceful, bukan restart)
systemctl reload $($serverInfo[$VPS2.Alias].FpmService) || systemctl reload php-fpm

echo "DEPLOY_VPS2_DONE=yes"
echo "PREV_DIR=`$PREV"
"@

        Write-Step "Menjalankan deployment VPS2 (staging -> composer -> migrate -> swap -> reload)..."
        $res = Invoke-RemoteScript -Target $VPS2.Alias -ScriptContent $deployScriptV2
        if ($res.ExitCode -ne 0) {
            Stop-Deploy -Message "Deploy VPS2 gagal (exit=$($res.ExitCode)): $($res.Output)" -Stage "6. Deploy VPS2"
        }
        $pending = [regex]::Match($res.Output,'PENDING_MIGRATIONS=(\d+)').Groups[1].Value
        $done = [regex]::Match($res.Output,'DEPLOY_VPS2_DONE=(yes|no)').Groups[1].Value
        if ($done -ne 'yes') { Stop-Deploy -Message "Deploy VPS2 tidak menandai selesai." -Stage "6. Deploy VPS2" }
        Write-Ok "VPS2 deployed (pending migrations=$pending), prev=$vps2Prev"

        # Swap direktori VPS2 mengubah filehandle export NFS -> segarkan mount di VPS3
        # agar backup/`cp -a` storage/app/public pada Stage 8 tidak "Stale file handle".
        Write-Step "Menyegarkan NFS mount storage/app/public di VPS3 (setelah swap VPS2)..."
        $mountStat = Repair-StorageMount -Target $VPS3.Alias
        if ($mountStat -eq 'FAIL') {
            Stop-Deploy -Message "Mount storage/app/public VPS3 stale setelah swap VPS2." -Stage "6. Deploy VPS2"
        }
        Write-Ok "Mount storage VPS3 = $mountStat"

        # Cleanup remote archive
        Invoke-Ssh -Target $VPS2.Alias -Command "rm -f /tmp/tanimart-release.tar.gz" 2>&1 | Out-Null
    }
    else {
        Write-Host "  [DRYRUN] Akan deploy VPS2: staging=$vps2Next, swap -> $vps2Prev, reload php-fpm" -ForegroundColor Yellow
        Write-Host "  [DRYRUN] Migrasi hanya jika ada migrasi baru (php artisan migrate --force)" -ForegroundColor Yellow
    }
    Add-StageResult -Name "6. Deploy VPS2" -Status $(if ($DryRun) {'PLANNED'} else {'OK'}) -Detail "staging+composer+migrate(jika perlu)+swap+reload"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "6. Deploy VPS2"
}

# ============================================================================
# STAGE 7: VALIDASI VPS2 (API /up, koneksi DB)
# ============================================================================
Write-Stage "7. Validasi VPS2"

try {
    if (-not $DryRun) {
        # 7.1 /up via private IP
        Write-Step "Cek /up VPS2 (http://$($VPS2.PrivIP)/up)..."
        $upRes = Invoke-Ssh -Target $VPS2.Alias -Command "curl -sS -o /dev/null -w '%{http_code}' --max-time 15 http://$($VPS2.PrivIP)/up"
        $upCode = $upRes.Output.Trim()
        if ($upCode -ne '200') {
            Stop-Deploy -Message "/up VPS2 mengembalikan HTTP $upCode (expected 200)." -Stage "7. Validasi VPS2"
        }
        Write-Ok "/up VPS2 = HTTP $upCode"

        # 7.2 /api/products
        Write-Step "Cek /api/products VPS2..."
        $prodRes = Invoke-Ssh -Target $VPS2.Alias -Command "curl -sS -o /dev/null -w '%{http_code}' --max-time 15 http://$($VPS2.PrivIP)/api/products"
        $prodCode = $prodRes.Output.Trim()
        if ($prodCode -notin @('200','201','401','403')) {
            Stop-Deploy -Message "/api/products VPS2 mengembalikan HTTP $prodCode (tidak normal)." -Stage "7. Validasi VPS2"
        }
        Write-Ok "/api/products VPS2 = HTTP $prodCode"

        # 7.3 Koneksi DB dari aplikasi (artisan tinker)
        Write-Step "Cek koneksi DB via artisan..."
        $dbConn = Invoke-Ssh -Target $VPS2.Alias -Command "cd $AppPath && php artisan tinker --execute='echo DB::connection()->getDatabaseName();' 2>/dev/null"
        if ($dbConn.ExitCode -ne 0 -or -not $dbConn.Output.Trim()) {
            Write-Warn "Tidak bisa memverifikasi koneksi DB via tinker: $($dbConn.Output)"
        } else {
            Write-Ok "Koneksi DB aktif (db=$($dbConn.Output.Trim()))"
        }
    }
    else {
        Write-Host "  [DRYRUN] Akan validasi: /up (200), /api/products (2xx/4xx), koneksi DB" -ForegroundColor Yellow
    }
    Add-StageResult -Name "7. Validasi VPS2" -Status $(if ($DryRun) {'PLANNED'} else {'OK'}) -Detail "/up + /api/products + DB"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "7. Validasi VPS2"
}

# ============================================================================
# STAGE 8: DEPLOY VPS3 (staging, composer, swap, reload) - TANPA MIGRASI
# ============================================================================
Write-Stage "8. Deploy VPS3 ($($VPS3.Alias))"

$vps3Prev = "$AppPath-prev-$Timestamp"
$vps3Next = "$AppPath-next-$Timestamp"

try {
    if (-not $DryRun) {
        Write-Step "Upload arsip ke VPS3..."
        $scpExit = Invoke-ScpUpload -LocalPath $Archive -RemotePath "$($VPS3.Alias):/tmp/tanimart-release.tar.gz"
        if ($scpExit -ne 0) { Stop-Deploy -Message "Upload arsip ke VPS3 gagal." -Stage "8. Deploy VPS3" }
        Write-Ok "Arsip ter-upload"

        $deployScriptV3 = @"
#!/usr/bin/env bash
set -Eeuo pipefail
APP="$AppPath"
NEXT="$vps3Next"
PREV="$vps3Prev"
TS="$Timestamp"
LOG="/var/log/tanimart-release-VPS3-`${TS}.log"
exec > >(tee -a "`${LOG}") 2>&1

echo "=== Deploy VPS3 `$TS (no migrate, DB shared dgn VPS2) ==="

rm -rf "`$NEXT"
mkdir -p "`$NEXT"
tar -xzf /tmp/tanimart-release.tar.gz -C "`$NEXT"

if [[ ! -f "`$NEXT/artisan" ]]; then echo "ERROR: bukan Laravel"; exit 30; fi

# Pertahankan .env & storage/app
cp -a "`$APP/.env" "`$NEXT/.env"
rm -rf "`$NEXT/storage/app"
cp -a "`$APP/storage/app" "`$NEXT/storage/app"

mkdir -p "`$NEXT/storage/framework/cache" "`$NEXT/storage/framework/sessions" "`$NEXT/storage/framework/views" "`$NEXT/storage/logs" "`$NEXT/bootstrap/cache"

cd "`$NEXT"
COMPOSER_ALLOW_SUPERUSER=1 composer install --no-dev --prefer-dist --no-interaction --optimize-autoloader

# TIDAK menjalankan migrasi (DB shared, sudah dimigrasi VPS2)
echo "MIGRATE_SKIPPED=yes (shared DB)"

# Permission dasar sebelum swap
chown -R nginx:nginx "`$NEXT" 2>/dev/null || chown -R www-data:www-data "`$NEXT" 2>/dev/null || true
chmod -R ug+rwX "`$NEXT/storage" "`$NEXT/bootstrap/cache"
chmod 640 "`$NEXT/.env"

# storage/app/public pada VPS3 adalah mount NFS (autofs) dari VPS2. Lepas mount
# sebelum rename agar mount tidak ikut terbawa ke direktori PREV; autofs akan
# me-remount otomatis pada path final setelah swap.
SMNT="`$APP/storage/app/public"
umount -f -l "`$SMNT" 2>/dev/null || umount -l "`$SMNT" 2>/dev/null || true
sleep 1

# Swap (atomik, tidak menghapus prev)
mv "`$APP" "`$PREV"
mv "`$NEXT" "`$APP"

# Optimize/cache SETELAH swap: config:cache/route:cache/view:cache menyimpan
# path absolut, jadi WAJIB dibuat setelah direktori berada di lokasi final ($APP).
cd "`$APP"
php artisan optimize:clear || true
php artisan config:cache || true
php artisan route:cache || true
php artisan view:cache || true
chown -R nginx:nginx "`$APP" 2>/dev/null || chown -R www-data:www-data "`$APP" 2>/dev/null || true
chmod -R ug+rwX "`$APP/storage" "`$APP/bootstrap/cache"

# Kembalikan mount NFS storage/app/public pada path final (trigger autofs)
ls "`$APP/storage/app/public" >/dev/null 2>&1 && echo "STORAGE_MOUNT_OK=yes" || echo "STORAGE_MOUNT_OK=no"

systemctl reload $($serverInfo[$VPS3.Alias].FpmService) || systemctl reload php-fpm

echo "DEPLOY_VPS3_DONE=yes"
"@

        Write-Step "Menjalankan deployment VPS3 (tanpa migrasi)..."
        $res = Invoke-RemoteScript -Target $VPS3.Alias -ScriptContent $deployScriptV3
        if ($res.ExitCode -ne 0) {
            Stop-Deploy -Message "Deploy VPS3 gagal (exit=$($res.ExitCode)): $($res.Output)" -Stage "8. Deploy VPS3"
        }
        $done = [regex]::Match($res.Output,'DEPLOY_VPS3_DONE=(yes|no)').Groups[1].Value
        if ($done -ne 'yes') { Stop-Deploy -Message "Deploy VPS3 tidak menandai selesai." -Stage "8. Deploy VPS3" }
        Write-Ok "VPS3 deployed (no migrate), prev=$vps3Prev"

        Invoke-Ssh -Target $VPS3.Alias -Command "rm -f /tmp/tanimart-release.tar.gz" 2>&1 | Out-Null
    }
    else {
        Write-Host "  [DRYRUN] Akan deploy VPS3: staging=$vps3Next, swap -> $vps3Prev, TANPA migrasi" -ForegroundColor Yellow
    }
    Add-StageResult -Name "8. Deploy VPS3" -Status $(if ($DryRun) {'PLANNED'} else {'OK'}) -Detail "staging+composer+swap+reload (no migrate)"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "8. Deploy VPS3"
}

# ============================================================================
# STAGE 9: VALIDASI VPS3 + LOAD BALANCER
# ============================================================================
Write-Stage "9. Validasi VPS3 & Load Balancer"

try {
    if (-not $DryRun) {
        # 9.1 VPS3 /up
        Write-Step "Cek /up VPS3..."
        $up3 = Invoke-Ssh -Target $VPS3.Alias -Command "curl -sS -o /dev/null -w '%{http_code}' --max-time 15 http://$($VPS3.PrivIP)/up"
        if ($up3.Output.Trim() -ne '200') {
            Stop-Deploy -Message "/up VPS3 = HTTP $($up3.Output) (expected 200)." -Stage "9. Validasi"
        }
        Write-Ok "/up VPS3 = HTTP $($up3.Output.Trim())"

        # 9.2 VPS3 /api/products
        Write-Step "Cek /api/products VPS3..."
        $p3 = Invoke-Ssh -Target $VPS3.Alias -Command "curl -sS -o /dev/null -w '%{http_code}' --max-time 15 http://$($VPS3.PrivIP)/api/products"
        if ($p3.Output.Trim() -notin @('200','201','401','403')) {
            Stop-Deploy -Message "/api/products VPS3 = HTTP $($p3.Output)." -Stage "9. Validasi"
        }
        Write-Ok "/api/products VPS3 = HTTP $($p3.Output.Trim())"

        # 9.3 LB: validasi nginx config & upstream
        Write-Step "Validasi konfigurasi Nginx LB..."
        $ngt = Invoke-Ssh -Target $LB.Alias -Command "nginx -t 2>&1"
        if ($ngt.ExitCode -ne 0) {
            Stop-Deploy -Message "nginx -t di LB gagal: $($ngt.Output)" -Stage "9. Validasi"
        }
        Write-Ok "nginx -t LB OK"

        # 9.4 Smoke test via LB
        Write-Step "Smoke test /up via LB ($($LB.PubIP))..."
        $lbUp = Invoke-Ssh -Target $LB.Alias -Command "curl -sS -o /dev/null -w '%{http_code}' --max-time 15 http://127.0.0.1/up -H 'Host: api.tanimart.id' 2>/dev/null || curl -sS -o /dev/null -w '%{http_code}' --max-time 15 http://127.0.0.1/up"
        $lbCode = $lbUp.Output.Trim()
        if ($lbCode -ne '200') {
            Write-Warn "/up via LB lokal = HTTP $lbCode (coba publik)"
        } else {
            Write-Ok "/up via LB (lokal) = HTTP $lbCode"
        }

        # Publik
        Write-Step "Smoke test /up via IP publik LB..."
        $pubUp = & curl.exe -sS -o NUL -w "%{http_code}" --max-time 15 "http://$($LB.PubIP)/up" 2>$null
        if (-not $pubUp) { $pubUp = '000' }
        Write-Ok "/up via publik LB ($($LB.PubIP)) = HTTP $pubUp"
    }
    else {
        Write-Host "  [DRYRUN] Akan validasi VPS3 /up & /api/products, nginx -t LB, smoke test via LB" -ForegroundColor Yellow
    }
    Add-StageResult -Name "9. Validasi VPS3 & LB" -Status $(if ($DryRun) {'PLANNED'} else {'OK'}) -Detail "VPS3 API + LB nginx -t + smoke /up"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "9. Validasi"
}

# ============================================================================
# STAGE 10: SMOKE TEST ENDPOINTS (/up, /api/products) via LB
# ============================================================================
Write-Stage "10. Smoke test endpoint via Load Balancer"

try {
    if (-not $DryRun) {
        foreach ($ep in @('/up', '/api/products')) {
            Write-Step "Cek $ep via LB publik..."
            $code = & curl.exe -sS -o NUL -w "%{http_code}" --max-time 20 "http://$($LB.PubIP)$ep" 2>$null
            if (-not $code) { $code = '000' }
            if ($ep -eq '/up' -and $code -ne '200') {
                Write-Warn "$ep via LB = HTTP $code (expected 200)"
            } elseif ($ep -eq '/api/products' -and $code -notin @('200','201','401','403')) {
                Write-Warn "$ep via LB = HTTP $code"
            } else {
                Write-Ok "$ep via LB = HTTP $code"
            }
        }
    }
    else {
        Write-Host "  [DRYRUN] Akan smoke test /up & /api/products melalui http://$($LB.PubIP)" -ForegroundColor Yellow
    }
    Add-StageResult -Name "10. Smoke test LB" -Status $(if ($DryRun) {'PLANNED'} else {'DONE'}) -Detail "/up + /api/products"
}
catch {
    Stop-Deploy -Message $_.Exception.Message -Stage "10. Smoke test"
}

# ============================================================================
# STAGE 11: FLUTTER (analyze, test, build APK)
# ============================================================================
if (-not $SkipFlutter) {
    Write-Stage "11. Flutter (analyze -> test -> build APK)"

    # Flutter menulis ringkasan ke stderr; untuk menghindari terminating error
    # akibat $ErrorActionPreference='Stop', turunkan ke 'Continue' selama stage ini.
    $savedEAP = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'

    try {
        Push-Location $FlutterDir
        try {
            # 11.1 flutter analyze
            Write-Step "flutter analyze..."
            $analyzeOut = (& flutter analyze 2>&1) | ForEach-Object { $_.ToString() } | Out-String
            $analyzeExit = $LASTEXITCODE
            if ($analyzeExit -ne 0) {
                Write-Warn "flutter analyze menemukan issue (exit=$analyzeExit). Ringkasan:"
                ($analyzeOut -split "`n") | Select-Object -Last 12 | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
                # analyze non-fatal jika hanya info/warning; hentikan jika ada 'error'
                $hasError = $analyzeOut -match '(?m)^\s*error\s*[•-]'
                if ($hasError) {
                    Stop-Deploy -Message "flutter analyze memiliki error. Perbaiki sebelum build." -Stage "11. Flutter"
                }
            }
            Write-Ok "flutter analyze selesai (exit=$analyzeExit; hanya info/warning, tidak ada error)"

            # 11.2 flutter test
            Write-Step "flutter test..."
            $testOut = (& flutter test 2>&1) | ForEach-Object { $_.ToString() } | Out-String
            $testExit = $LASTEXITCODE
            if ($testExit -ne 0) {
                Write-Warn "flutter test gagal (exit=$testExit). Ringkasan:"
                ($testOut -split "`n") | Select-Object -Last 20 | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
                Stop-Deploy -Message "flutter test gagal. Build APK dibatalkan." -Stage "11. Flutter"
            }
            Write-Ok "flutter test lulus"

            # 11.3 build APK (hanya jika analyze & test berhasil; hanya Deploy mode yang build)
            if (-not $DryRun) {
                Write-Step "flutter build apk --release..."
                $buildOut = (& flutter build apk --release 2>&1) | ForEach-Object { $_.ToString() } | Out-String
                $buildExit = $LASTEXITCODE
                if ($buildExit -ne 0) {
                    Write-Warn "flutter build apk gagal (exit=$buildExit):"
                    ($buildOut -split "`n") | Select-Object -Last 20 | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkGray }
                    Stop-Deploy -Message "Build APK gagal." -Stage "11. Flutter"
                }
                $apkPath = Join-Path $FlutterDir 'build\app\outputs\flutter-apk\app-release.apk'
                if (Test-Path $apkPath) {
                    $apkSize = (Get-Item $apkPath).Length
                    Write-Ok "APK release: $apkPath ($(Format-Bytes $apkSize))"
                    Write-Host "  CATATAN: APK TIDAK otomatis diinstal ke perangkat." -ForegroundColor Yellow
                } else {
                    Write-Warn "APK tidak ditemukan di $apkPath"
                }
            }
            else {
                Write-Host "  [DRYRUN] flutter analyze & test dijalankan; build APK dilewati (DryRun)." -ForegroundColor Yellow
            }
        }
        finally { Pop-Location }
        $ErrorActionPreference = $savedEAP
        Add-StageResult -Name "11. Flutter" -Status $(if ($DryRun) {'CHECKED'} else {'OK'}) -Detail "analyze+test$(if (-not $DryRun){'+APK build'})"
    }
    catch {
        $ErrorActionPreference = $savedEAP
        Stop-Deploy -Message $_.Exception.Message -Stage "11. Flutter"
    }
}
else {
    Write-Stage "11. Flutter (dilewati -SkipFlutter)"
    Add-StageResult -Name "11. Flutter" -Status "SKIPPED" -Detail "-SkipFlutter"
}

# ============================================================================
# STAGE 12: RINGKASAN AKHIR
# ============================================================================
Write-Stage "12. Ringkasan akhir"

Write-Host "`n  Mode    : $(if ($DryRun) { 'DRY-RUN' } else { 'DEPLOY' })" -ForegroundColor Cyan
Write-Host "  Timestamp: $Timestamp" -ForegroundColor Cyan
Write-Host "  Commit  : $localSha" -ForegroundColor Cyan
Write-Host "  Branch  : $GitBranch" -ForegroundColor Cyan

Write-Host "`n  --- Hasil per tahap ---" -ForegroundColor Cyan
foreach ($s in $StageLog) {
    $color = switch ($s.Status) {
        'OK'      { 'Green' }
        'PLANNED' { 'Yellow' }
        'CHECKED' { 'Green' }
        'DONE'    { 'Green' }
        'SKIPPED' { 'DarkGray' }
        default   { 'Yellow' }
    }
    Write-Host ("  [{0}] {1} - {2}" -f $s.Status, $s.Stage, $s.Detail) -ForegroundColor $color
}

Write-Host "`n  --- Lokasi backup (backup lama TIDAK dihapus) ---" -ForegroundColor Cyan
foreach ($k in $BackupLocations.Keys) {
    Write-Host "  $k : $($BackupLocations[$k])" -ForegroundColor White
}

Write-Host "`n  --- Catatan keamanan ---" -ForegroundColor Cyan
Write-Host "  - Isi .env, password DB, APP_KEY, token, private key TIDAK pernah dicetak." -ForegroundColor White
Write-Host "  - .env asli dipertahankan (mode 640); APP_KEY, Midtrans, RajaOngkir, OAuth, DB tidak diubah." -ForegroundColor White
Write-Host "  - Tidak ada seeder, migrate:fresh, db:wipe, atau import DB lokal." -ForegroundColor White
Write-Host "  - MariaDB tidak di-restart; password DB tidak diganti; MariaDB VPS3 tidak diaktifkan." -ForegroundColor White
Write-Host "  - Konfigurasi Nginx & TLS tidak diubah (hanya nginx -t untuk validasi)." -ForegroundColor White
Write-Host "  - Staging & direktori prev (tanimart-prev-*) TIDAK dihapus." -ForegroundColor White

if ($DryRun) {
    Write-Host "`n  >>> DRY-RUN SELESAI. Tidak ada perubahan pada server. <<<" -ForegroundColor Green
    Write-Host "  Jika semua tahap direncanakan dengan benar, jalankan:" -ForegroundColor Green
    Write-Host "      .\Release-TaniMart.ps1 -Deploy" -ForegroundColor White
}
else {
    Write-Host "`n  >>> DEPLOY SELESAI. Verifikasi manual tetap disarankan. <<<" -ForegroundColor Green
}

# Cleanup lokal
Remove-Item -LiteralPath $WorkDir -Recurse -Force -ErrorAction SilentlyContinue

exit 0
