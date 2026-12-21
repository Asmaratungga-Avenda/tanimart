# TaniMart one-run deployment to VPS2 (AlmaLinux 8)
# Run from Windows PowerShell 5.1 or PowerShell 7 as the project owner.
# Requires: ssh, scp, tar.exe; SSH alias tani-app1 must authenticate as root.
$ErrorActionPreference = 'Stop'

$Target = 'tani-app1'
$PublicIP = '103.253.212.3'
$Domain = 'api.tanimart.id'
$Root = 'D:\TUGAS\Semester 5\PAPB\UTS'
$Candidates = @(
    (Join-Path $Root 'B'),
    (Join-Path (Get-Location).Path 'B'),
    (Join-Path $Root 'TokoTani_Backend'),
    (Join-Path $Root 'TokoTani\TokoTani_Backend')
)

function Stop-Deploy([string]$Message) {
    Write-Host "`nGAGAL / DIHENTIKAN: $Message" -ForegroundColor Red
    exit 1
}
function Read-DotEnv([string]$Path) {
    $result = @{}
    if (!(Test-Path $Path)) { return $result }
    foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.*)$') {
            $key = $Matches[1]; $value = $Matches[2].Trim()
            if ($value.Length -ge 2 -and (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'")))) {
                $value = $value.Substring(1, $value.Length - 2)
            }
            $result[$key] = $value
        }
    }
    return $result
}

Write-Host '=== TaniMart deployment: VPS2 ===' -ForegroundColor Cyan
$Backend = $Candidates | Where-Object { (Test-Path -LiteralPath (Join-Path $_ 'artisan')) -and (Test-Path -LiteralPath (Join-Path $_ 'composer.json')) } | Select-Object -First 1
if (!$Backend) { Stop-Deploy "Folder Laravel B tidak ditemukan. Pastikan folder B berada di $Root dan berisi artisan serta composer.json" }
if (!(Test-Path (Join-Path $Backend 'composer.lock'))) { Stop-Deploy 'composer.lock tidak ditemukan. Deployment produksi dihentikan agar versi dependency tidak berubah tanpa kontrol.' }
$EnvPath = Join-Path $Backend '.env'
if (!(Test-Path $EnvPath)) {
    if (Test-Path (Join-Path $Backend '.env.example')) {
        Write-Warning '.env tidak ditemukan; .env.example akan digunakan. Integrasi pembayaran/pengiriman mungkin belum memiliki secret produksi.'
        $EnvPath = Join-Path $Backend '.env.example'
    } else { Stop-Deploy '.env dan .env.example tidak ditemukan.' }
}

foreach ($cmd in @('ssh','scp','tar.exe')) {
    if (!(Get-Command $cmd -ErrorAction SilentlyContinue)) { Stop-Deploy "Perintah $cmd tidak tersedia di Windows." }
}

Write-Host "Backend lokal: $Backend"
Write-Host 'Memeriksa akses SSH root ke VPS2...'
$sshCheck = & ssh -o BatchMode=yes -o ConnectTimeout=12 $Target 'id -u; cat /etc/os-release | head -n 2' 2>&1
if ($LASTEXITCODE -ne 0 -or (($sshCheck | Out-String) -notmatch '(?m)^0\s*$')) {
    $sshCheck | ForEach-Object { Write-Host $_ }
    Stop-Deploy 'SSH ke VPS2 tidak berhasil sebagai root. Tidak ada perubahan pada server.'
}
$sshCheck | ForEach-Object { Write-Host $_ }

# Create a temporary deployment bundle. .env is included and transferred only over SSH/SCP.
$Work = Join-Path $env:TEMP ('tanimart-deploy-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Work | Out-Null
$Archive = Join-Path $Work 'tanimart.tar.gz'
$RemoteScript = Join-Path $Work 'deploy.sh'
$SqlDump = Join-Path $Work 'tanimart.sql'
$HasDump = $false

try {
    Write-Host 'Membuat arsip source Laravel (vendor dan cache lokal tidak disertakan)...'
    Push-Location $Backend
    try {
        & tar.exe -czf $Archive --exclude=.git --exclude=vendor --exclude=node_modules --exclude='storage/logs/*' --exclude='bootstrap/cache/*' .
        if ($LASTEXITCODE -ne 0 -or !(Test-Path $Archive)) { Stop-Deploy 'Gagal membuat arsip source Laravel.' }
    } finally { Pop-Location }

    # Best-effort database export from local .env; never seed dummy production records.
    $envValues = Read-DotEnv $EnvPath
    $dbHost = if ($envValues.ContainsKey('DB_HOST')) { $envValues['DB_HOST'] } else { '127.0.0.1' }
    $dbPort = if ($envValues.ContainsKey('DB_PORT')) { $envValues['DB_PORT'] } else { '3306' }
    $dbName = if ($envValues.ContainsKey('DB_DATABASE')) { $envValues['DB_DATABASE'] } else { '' }
    $dbUser = if ($envValues.ContainsKey('DB_USERNAME')) { $envValues['DB_USERNAME'] } else { 'root' }
    $dbPass = if ($envValues.ContainsKey('DB_PASSWORD')) { $envValues['DB_PASSWORD'] } else { '' }
    $dumpExe = $null
    $foundDump = Get-Command mysqldump.exe -ErrorAction SilentlyContinue
    if ($foundDump) { $dumpExe = $foundDump.Source }
    if (!$dumpExe -and (Test-Path 'C:\xampp\mysql\bin\mysqldump.exe')) { $dumpExe = 'C:\xampp\mysql\bin\mysqldump.exe' }
    if (!$dumpExe) {
        $laragonDump = Get-ChildItem 'C:\laragon\bin\mysql' -Filter mysqldump.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($laragonDump) { $dumpExe = $laragonDump.FullName }
    }
    if ($dbName -and $dumpExe -and ($dbHost -eq '127.0.0.1' -or $dbHost -eq 'localhost')) {
        Write-Host "Mencoba backup database lokal '$dbName'..."
        $env:MYSQL_PWD = $dbPass
        try {
            $dumpErr = Join-Path $Work 'mysqldump-error.txt'
            $dumpCmd = '"' + $dumpExe + '" --host=' + $dbHost + ' --port=' + $dbPort + ' --user=' + $dbUser + ' --single-transaction --routines --triggers --default-character-set=utf8mb4 ' + $dbName + ' > "' + $SqlDump + '" 2> "' + $dumpErr + '"'
            & cmd.exe /d /c $dumpCmd
            if ($LASTEXITCODE -eq 0 -and (Test-Path $SqlDump) -and (Get-Item $SqlDump).Length -gt 100) { $HasDump = $true }
            else { Write-Warning 'Export database lokal gagal. Migrasi akan dijalankan di server tanpa menambahkan data dummy.' }
        } finally { Remove-Item Env:\MYSQL_PWD -ErrorAction SilentlyContinue }
    } else {
        Write-Warning 'Database lokal tidak dapat diekspor otomatis (mysqldump/DB lokal tidak ditemukan). Skrip tidak akan membuat data dummy.'
    }

    Write-Host 'Mengirim source dan skrip deployment ke VPS2...'
    & scp -q $Archive "${Target}:/tmp/tanimart-deploy.tar.gz"
    if ($LASTEXITCODE -ne 0) { Stop-Deploy 'Upload source ke VPS2 gagal.' }
    if ($HasDump) {
        & scp -q $SqlDump "${Target}:/tmp/tanimart-database.sql"
        if ($LASTEXITCODE -ne 0) { Stop-Deploy 'Upload backup database ke VPS2 gagal.' }
    }

    $remote = @'
#!/usr/bin/env bash
set -Eeuo pipefail
TARGET_IP="103.253.212.3"
APP="/var/www/tanimart"
STAMP="$(date +%Y%m%d-%H%M%S)"
LOG="/var/log/tanimart-deploy-${STAMP}.log"
exec > >(tee -a "$LOG") 2>&1
trap 'echo "DEPLOYMENT ERROR at line $LINENO. See log: $LOG"' ERR

if [[ "$(id -u)" != "0" ]]; then echo 'ERROR: must run as root'; exit 20; fi
if [[ ! -f /etc/almalinux-release && ! -f /etc/redhat-release ]]; then echo 'ERROR: expected AlmaLinux/RHEL-family VPS'; exit 21; fi

# Backup existing app and web-server configuration before touching either.
mkdir -p /var/backups/tanimart
if [[ -d "$APP" ]]; then cp -a "$APP" "/var/backups/tanimart/predeploy-${STAMP}"; echo "Existing app backed up to /var/backups/tanimart/predeploy-${STAMP}"; fi
if [[ -d /etc/nginx/conf.d ]]; then cp -a /etc/nginx/conf.d "/var/backups/tanimart/nginx-conf-${STAMP}"; fi
if [[ -f /etc/nginx/conf.d/default.conf ]]; then mv /etc/nginx/conf.d/default.conf "/etc/nginx/conf.d/default.conf.disabled-${STAMP}"; fi

# Enable required repositories and install runtime packages.
dnf install -y dnf-utils curl ca-certificates tar unzip git firewalld mariadb-server nginx epel-release
dnf config-manager --set-enabled powertools >/dev/null 2>&1 || true
dnf install -y https://rpms.remirepo.net/enterprise/remi-release-8.rpm
dnf module reset php -y
dnf module enable php:remi-8.3 -y
dnf install -y php php-cli php-fpm php-common php-mysqlnd php-xml php-mbstring php-curl php-zip php-gd php-bcmath php-intl php-opcache php-process php-sodium policycoreutils-python-utils || dnf install -y php php-cli php-fpm php-mysqlnd php-xml php-mbstring php-curl php-zip php-gd php-bcmath php-intl php-opcache php-process php-sodium
if ! command -v composer >/dev/null 2>&1; then
  php -r "copy('https://getcomposer.org/installer', '/tmp/composer-setup.php');"
  php /tmp/composer-setup.php --install-dir=/usr/local/bin --filename=composer
  rm -f /tmp/composer-setup.php
fi

# Keep SSH reachable; only add web services to active firewalld zones.
systemctl enable --now firewalld
systemctl enable --now mariadb
ACTIVE_ZONES="$(firewall-cmd --get-active-zones | awk '/^[^[:space:]]/{print $1}')"
if [[ -z "$ACTIVE_ZONES" ]]; then ACTIVE_ZONES="$(firewall-cmd --get-default-zone)"; fi
for z in $ACTIVE_ZONES; do
  firewall-cmd --permanent --zone="$z" --add-service=ssh >/dev/null || true
  firewall-cmd --permanent --zone="$z" --add-service=http >/dev/null
  firewall-cmd --permanent --zone="$z" --add-service=https >/dev/null
 done
firewall-cmd --reload

# Create a dedicated local database/user; preserve any existing VPS2 database.
DB_PASS="$(openssl rand -hex 24)"
mysql -uroot <<SQL
CREATE DATABASE IF NOT EXISTS tanimart CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'tanimart_app'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
ALTER USER 'tanimart_app'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
CREATE USER IF NOT EXISTS 'tanimart_app'@'localhost' IDENTIFIED BY '${DB_PASS}';
ALTER USER 'tanimart_app'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON tanimart.* TO 'tanimart_app'@'127.0.0.1';
GRANT ALL PRIVILEGES ON tanimart.* TO 'tanimart_app'@'localhost';
FLUSH PRIVILEGES;
SQL

# Stage source without deleting the previous release.
rm -rf /var/www/tanimart-new
mkdir -p /var/www/tanimart-new
 tar -xzf /tmp/tanimart-deploy.tar.gz -C /var/www/tanimart-new
if [[ ! -f /var/www/tanimart-new/artisan || ! -f /var/www/tanimart-new/composer.json ]]; then echo 'ERROR: uploaded archive is not a Laravel project'; exit 22; fi
if [[ ! -f /var/www/tanimart-new/.env ]]; then
  if [[ -f /var/www/tanimart-new/.env.example ]]; then cp /var/www/tanimart-new/.env.example /var/www/tanimart-new/.env; else echo 'ERROR: no .env or .env.example in source'; exit 23; fi
fi

# Set production values without printing secrets.
python3 - "$APP" "$DB_PASS" "$TARGET_IP" <<'PY'
import pathlib, re, sys
app = pathlib.Path('/var/www/tanimart-new')
secret, ip = sys.argv[2], sys.argv[3]
p = app / '.env'
text = p.read_text(errors='replace')
updates = {
 'APP_ENV':'production', 'APP_DEBUG':'false', 'APP_URL':f'http://{ip}',
 'DB_CONNECTION':'mysql', 'DB_HOST':'127.0.0.1', 'DB_PORT':'3306',
 'DB_DATABASE':'tanimart', 'DB_USERNAME':'tanimart_app', 'DB_PASSWORD':secret,
 'SESSION_SECURE_COOKIE':'false'
}
for key, value in updates.items():
    line = re.compile(rf'(?m)^{re.escape(key)}=.*$')
    replacement = f'{key}={value}'
    if line.search(text): text = line.sub(lambda _: replacement, text)
    else: text += ('\n' if not text.endswith('\n') else '') + replacement + '\n'
p.write_text(text)
PY

# Import local DB only when the VPS database is empty. Back up populated VPS DB and never overwrite it.
REMOTE_TABLES="$(mysql -N -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='tanimart'")"
if [[ "$REMOTE_TABLES" -gt 0 ]]; then
  mysql -uroot -e "SELECT 1" >/dev/null
  mysqldump -uroot --single-transaction --routines --triggers tanimart > "/var/backups/tanimart/tanimart-vps2-before-${STAMP}.sql"
  echo "Existing VPS2 database preserved and backed up; local dump will NOT overwrite it."
elif [[ -s /tmp/tanimart-database.sql ]]; then
  echo 'Importing local database backup into empty VPS2 database...'
  mysql -uroot tanimart < /tmp/tanimart-database.sql
else
  echo 'No local SQL dump found; migrations will create schema without dummy seed data.'
fi

cd /var/www/tanimart-new
COMPOSER_ALLOW_SUPERUSER=1 composer install --no-dev --prefer-dist --no-interaction --optimize-autoloader
if ! grep -qE '^APP_KEY=base64:.+' .env; then php artisan key:generate --force; else echo 'Existing APP_KEY retained.'; fi
php artisan migrate --force
php artisan storage:link || true
php artisan optimize:clear

# Configure PHP-FPM to use the nginx account and a predictable socket.
if [[ -f /etc/php-fpm.d/www.conf ]]; then
  sed -ri 's/^user\s*=.*/user = nginx/' /etc/php-fpm.d/www.conf
  sed -ri 's/^group\s*=.*/group = nginx/' /etc/php-fpm.d/www.conf
  sed -ri 's/^;?listen\.owner\s*=.*/listen.owner = nginx/' /etc/php-fpm.d/www.conf
  sed -ri 's/^;?listen\.group\s*=.*/listen.group = nginx/' /etc/php-fpm.d/www.conf
fi

# Prepare writable Laravel directories.
chown -R nginx:nginx /var/www/tanimart-new
chmod -R ug+rwX /var/www/tanimart-new/storage /var/www/tanimart-new/bootstrap/cache
rm -rf "$APP"
mv /var/www/tanimart-new "$APP"

# SELinux: grant only the Laravel writable paths when enforcement is active.
if command -v getenforce >/dev/null 2>&1 && [[ "$(getenforce)" == "Enforcing" ]]; then
  semanage fcontext -a -t httpd_sys_rw_content_t '/var/www/tanimart/storage(/.*)?' 2>/dev/null || semanage fcontext -m -t httpd_sys_rw_content_t '/var/www/tanimart/storage(/.*)?'
  semanage fcontext -a -t httpd_sys_rw_content_t '/var/www/tanimart/bootstrap/cache(/.*)?' 2>/dev/null || semanage fcontext -m -t httpd_sys_rw_content_t '/var/www/tanimart/bootstrap/cache(/.*)?'
  setsebool -P httpd_can_network_connect_db on
  restorecon -RF /var/www/tanimart
fi

cat > /etc/nginx/conf.d/tanimart.conf <<'NGINX'
server {
    listen 80 default_server;
    server_name _;
    root /var/www/tanimart/public;
    index index.php index.html;
    client_max_body_size 20m;
    add_header X-Content-Type-Options nosniff always;
    add_header X-Frame-Options SAMEORIGIN always;
    add_header Referrer-Policy strict-origin-when-cross-origin always;
    location / { try_files $uri $uri/ /index.php?$query_string; }
    location ~ \.php$ {
        try_files $uri =404;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
        fastcgi_param HTTP_PROXY "";
        fastcgi_pass unix:/run/php-fpm/www.sock;
    }
    location ~ /\.(?!well-known).* { deny all; }
}
NGINX

nginx -t
systemctl restart php-fpm
systemctl enable --now nginx mariadb
dnf install -y cronie
systemctl enable --now crond
printf '%s\n' '* * * * * nginx cd /var/www/tanimart && php artisan schedule:run >/dev/null 2>&1' > /etc/cron.d/tanimart-scheduler
chmod 0644 /etc/cron.d/tanimart-scheduler
systemctl restart nginx

# Check DNS. Issue Let's Encrypt certificate only if the domain already points here.
DOMAIN="api.tanimart.id"
DOMAIN_IP="$(getent ahostsv4 "$DOMAIN" 2>/dev/null | awk 'NR==1{print $1}' || true)"
if [[ "$DOMAIN_IP" == "$TARGET_IP" ]]; then
  if dnf install -y certbot python3-certbot-nginx; then
    certbot --nginx -d "$DOMAIN" --non-interactive --agree-tos --register-unsafely-without-email --redirect || echo 'WARNING: automatic TLS issuance failed; inspect DNS/port 80 and rerun certbot.'
  fi
else
  echo "TLS SKIPPED: $DOMAIN resolves to '${DOMAIN_IP:-no DNS record}', not $TARGET_IP. Point its DNS A record to $TARGET_IP, then issue TLS."
fi

# Laravel production config cache after all environment settings.
cd "$APP"
php artisan config:cache
chown -R nginx:nginx "$APP/storage" "$APP/bootstrap/cache"

HTTP_CODE="$(curl -sS -o /tmp/tanimart-http-body.txt -w '%{http_code}' -H 'Host: api.tanimart.id' http://127.0.0.1/ || true)"
echo "LOCAL_HTTP_STATUS=$HTTP_CODE"
echo "PHP_VERSION=$(php -r 'echo PHP_VERSION;')"
echo "APP_PATH=$APP"
echo "DB_SERVICE=$(systemctl is-active mariadb)"
echo "NGINX_SERVICE=$(systemctl is-active nginx)"
echo "PHP_FPM_SERVICE=$(systemctl is-active php-fpm)"
echo "DEPLOY_LOG=$LOG"
rm -f /tmp/tanimart-deploy.tar.gz /tmp/tanimart-database.sql
'@
    [System.IO.File]::WriteAllText($RemoteScript, $remote, (New-Object System.Text.UTF8Encoding($false)))
    & scp -q $RemoteScript "${Target}:/tmp/tanimart-deploy.sh"
    if ($LASTEXITCODE -ne 0) { Stop-Deploy 'Upload deployment script ke VPS2 gagal.' }

    Write-Host 'Menjalankan instalasi dan deployment pada VPS2. Jangan tutup jendela ini...' -ForegroundColor Yellow
    & ssh -o BatchMode=yes -o ConnectTimeout=15 $Target 'bash /tmp/tanimart-deploy.sh'
    $remoteExit = $LASTEXITCODE
    if ($remoteExit -ne 0) {
        Write-Warning "Deployment di server berhenti dengan exit code $remoteExit. Backup dibuat sebelum perubahan; periksa log server di /var/log/tanimart-deploy-*.log."
        exit $remoteExit
    }

    Write-Host "`nMenguji akses HTTP dari komputer ini..." -ForegroundColor Cyan
    try {
        $response = Invoke-WebRequest -Uri "http://$PublicIP" -UseBasicParsing -TimeoutSec 20
        Write-Host "HTTP externo: $([int]$response.StatusCode)" -ForegroundColor Green
    } catch {
        Write-Warning "VPS selesai dikonfigurasi, tetapi tes HTTP publik gagal: $($_.Exception.Message)"
    }

    Write-Host "`n=== RINGKASAN ===" -ForegroundColor Cyan
    Write-Host "Backend: $Backend"
    Write-Host "VPS2: $PublicIP"
    Write-Host "Alamat HTTP sementara: http://$PublicIP"
    Write-Host "Domain target: $Domain"
    Write-Host 'HTTPS hanya aktif otomatis jika DNS api.tanimart.id sudah mengarah ke VPS2.'
    Write-Host 'Catatan: pastikan variabel API Midtrans/RajaOngkir dan akun admin produksi sudah benar. Skrip tidak menjalankan seeder dummy.'
} finally {
    Remove-Item -LiteralPath $Work -Recurse -Force -ErrorAction SilentlyContinue
}
