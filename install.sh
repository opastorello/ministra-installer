#!/usr/bin/env bash
#
# Ministra TV Platform 5.6.10 — Fully Automated Installer
# Supports: Ubuntu 16.04 LTS (native PHP 7.0) — RECOMMENDED
#           Ubuntu 18.04 LTS (PHP 7.0 via manual deb)
#
# Fixed & self-contained
# 100% non-interactive. Run and walk away.
#
# Usage:
#   sudo bash install_ministra_5610.sh
#   sudo bash install_ministra_5610.sh --rootpass S3nh4 --stalkerpass Stk123 --timezone America/Sao_Paulo
#
# IMPORTANT: ionCube core files are encoded for PHP 5.6.
#            Only PHP 7.0 ionCube loader can decode them.
#            PHP 7.1+ will NOT work.
#

set -e

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

step() { echo -e "${CYAN}[*]${NC} $1"; }
ok()   { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
fail() { echo -e "${RED}[-]${NC} $1"; exit 1; }

# =========================================================================
# Parse Arguments
# =========================================================================

ROOTPASS=""
STALKERPASS=""
TIMEZONE="America/Sao_Paulo"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --rootpass)    ROOTPASS="$2";    shift 2 ;;
        --stalkerpass) STALKERPASS="$2"; shift 2 ;;
        --timezone)    TIMEZONE="$2";    shift 2 ;;
        --help|-h)
            echo "Usage: sudo bash $0 [--rootpass PASS] [--stalkerpass PASS] [--timezone TZ]"
            echo ""
            echo "  --rootpass     MySQL root password (auto-generated if omitted)"
            echo "  --stalkerpass  MySQL stalker user password (auto-generated if omitted)"
            echo "  --timezone     System timezone (default: America/Sao_Paulo)"
            exit 0
            ;;
        *) fail "Argumento desconhecido: $1 (use --help)" ;;
    esac
done

# =========================================================================
# Validations
# =========================================================================

if [ "$EUID" -ne 0 ]; then
    fail "Execute como root: sudo bash $0"
fi

if [ ! -f /etc/lsb-release ]; then
    fail "Sistema não é Ubuntu. Abortando."
fi

OS_VERSION=$(grep "DISTRIB_RELEASE" /etc/lsb-release 2>/dev/null | cut -d= -f2)
OS_CODENAME=$(grep "DISTRIB_CODENAME" /etc/lsb-release 2>/dev/null | cut -d= -f2)

case "$OS_VERSION" in
    16.04*) ok "Ubuntu 16.04 (Xenial) — PHP 7.0 nativo. Perfeito." ;;
    18.04*) warn "Ubuntu 18.04 (Bionic) — PHP 7.0 não está mais no PPA."
            warn "Tentaremos instalar PHP 7.0 via pacote manual." ;;
    *)      fail "Ubuntu $OS_VERSION não é suportado. Use Ubuntu 16.04 LTS (recomendado) ou 18.04 LTS." ;;
esac

# Internet check
if ping -c 1 -W 3 8.8.8.8 > /dev/null 2>&1; then
    ok "Internet OK"
elif ping -c 1 -W 3 1.1.1.1 > /dev/null 2>&1; then
    ok "Internet OK"
else
    warn "Ping falhou — pode ser firewall. Tentando continuar..."
fi

# Disk space check
FREE_MB=$(df /var --output=avail -BM 2>/dev/null | tail -1 | tr -d 'M ' 2>/dev/null) || FREE_MB="unknown"
if [ "$FREE_MB" != "unknown" ] && [ "$FREE_MB" -lt 500 ] 2>/dev/null; then
    fail "Espaço insuficiente: ${FREE_MB}MB livre (precisa 500MB+)"
fi

# Auto-generate passwords if not provided
gen_pass() { tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c 16 || echo "MinistraPass$(date +%s)"; }

# Check for credentials from previous install attempt
PREV_CREDS="/root/ministra_credentials.txt"
if [ -z "$ROOTPASS" ] && [ -f "$PREV_CREDS" ]; then
    ROOTPASS=$(grep -oP 'MySQL Root:.*/ \K\S+' "$PREV_CREDS" 2>/dev/null || true)
    [ -n "$ROOTPASS" ] && warn "MySQL root password recuperada de instalação anterior"
fi
if [ -z "$STALKERPASS" ] && [ -f "$PREV_CREDS" ]; then
    STALKERPASS=$(grep -oP 'MySQL Stalker:.*/ \K\S+' "$PREV_CREDS" 2>/dev/null || true)
    [ -n "$STALKERPASS" ] && warn "MySQL stalker password recuperada de instalação anterior"
fi

if [ -z "$ROOTPASS" ]; then
    ROOTPASS=$(gen_pass)
    warn "MySQL root password auto-gerada"
fi
if [ -z "$STALKERPASS" ]; then
    STALKERPASS=$(gen_pass)
    warn "MySQL stalker password auto-gerada"
fi

# Download sources (primary + fallbacks)
MINISTRA_URLS=(
    "https://download.ministra.com/downloads/159934057961c4dfe9153ee02d7e3fb1/ministra-5.6.10.zip"
    "http://download.ministra.com/downloads/159934057961c4dfe9153ee02d7e3fb1/ministra-5.6.10.zip"
    "https://github.com/opastorello/ministra-installer/releases/download/v5.6.10/ministra-5.6.10.zip"
)
MINISTRA_ZIP="ministra-5.6.10.zip"

START_TIME=$(date +%s)

echo ""
echo -e "${BOLD}#########################################################################${NC}"
echo -e "${BOLD}  Ministra TV Platform 5.6.10 — Automated Installer${NC}"
echo -e "${BOLD}#########################################################################${NC}"
echo ""
echo "  OS:       Ubuntu $OS_VERSION ($OS_CODENAME)"
echo "  Timezone: $TIMEZONE"
echo "  Início:   $(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# =========================================================================
# Phase 1: System Setup
# =========================================================================

step "Corrigindo dpkg/apt (caso haja pacotes quebrados)..."
dpkg --configure -a 2>/dev/null || true
apt-get -f install -y 2>/dev/null || true

step "Configurando locales e timezone..."
apt-get update > /dev/null 2>&1 || true
apt-get install -y locales tzdata > /dev/null 2>&1 || true
locale-gen en_US.UTF-8 > /dev/null 2>&1
export LANG=en_US.UTF-8
export LC_CTYPE=en_US.UTF-8
export LC_ALL=en_US.UTF-8
ok "Locales OK"

step "Configurando timezone: $TIMEZONE"
ln -fs "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
dpkg-reconfigure --frontend noninteractive tzdata > /dev/null 2>&1
ok "Timezone OK"

# =========================================================================
# Phase 2: Base Packages
# =========================================================================

step "Instalando pacotes base..."
export DEBIAN_FRONTEND="noninteractive"
apt-get install -y software-properties-common dialog net-tools wget git curl \
    nano sudo unzip python3 ca-certificates 2>&1 | tail -5 || fail "Falha ao instalar pacotes base"
update-ca-certificates 2>/dev/null || true
ok "Pacotes base OK"

# =========================================================================
# Phase 3: PHP 7.0
# =========================================================================

step "Instalando PHP 7.0..."

if [[ "$OS_VERSION" == 16.04* ]]; then
    # PHP 7.0 native on 16.04. Some extensions use generic php-* names.
    apt-get install -y \
        php7.0 php7.0-dev php7.0-mcrypt php7.0-intl \
        php7.0-mbstring php7.0-zip php7.0-xml php7.0-gettext \
        php7.0-soap php7.0-mysql php7.0-curl \
        php7.0-sqlite3 php7.0-tidy \
        php-geoip php-imagick php-memcache php-memcached \
        memcached php-pear libapache2-mod-php7.0 2>&1 | tail -5

elif [[ "$OS_VERSION" == 18.04* ]]; then
    # PHP 7.0 not in ondrej PPA for Bionic anymore.
    # Strategy: add ondrej PPA (for dependencies) + Xenial source (for php7.0 packages)
    warn "Configurando repositórios para PHP 7.0 no 18.04..."

    # Add ondrej PPA key and Bionic repo (provides php-common, dependencies)
    add-apt-repository ppa:ondrej/php -y > /dev/null 2>&1 || true

    # Add Xenial source for actual php7.0 packages
    echo "deb http://ppa.launchpad.net/ondrej/php/ubuntu xenial main" > /etc/apt/sources.list.d/ondrej-php-xenial.list
    apt-get update > /dev/null 2>&1 || true

    # Pin php7.0 packages from xenial with higher priority
    cat > /etc/apt/preferences.d/php7.0-xenial.pref << 'PINEOF'
Package: php7.0*
Pin: release n=xenial
Pin-Priority: 900
PINEOF

    apt-get update > /dev/null 2>&1 || true

    # Install PHP 7.0 — show output so errors are visible
    step "Instalando PHP 7.0 via Xenial source..."
    set +e
    apt-get install -y \
        php7.0 php7.0-dev php7.0-mcrypt php7.0-intl \
        php7.0-mbstring php7.0-zip php7.0-xml php7.0-gettext \
        php7.0-soap php7.0-mysql php7.0-curl \
        php7.0-sqlite3 php7.0-tidy \
        php-pear libapache2-mod-php7.0 2>&1 | tail -5
    PHP70_OK=$?
    set -e

    if [ $PHP70_OK -ne 0 ] || ! command -v php7.0 &> /dev/null; then
        warn "Xenial source falhou. Tentando instalar via .deb direto..."

        # Fallback: download php7.0 debs from Launchpad archive
        cd /tmp
        PHP70_BASE="http://ppa.launchpad.net/ondrej/php/ubuntu/pool/main/p/php7.0"
        wget -q "${PHP70_BASE}/php7.0-common_7.0.33-29+ubuntu16.04.1+deb.sury.org+1_amd64.deb" 2>/dev/null || true
        wget -q "${PHP70_BASE}/php7.0-cli_7.0.33-29+ubuntu16.04.1+deb.sury.org+1_amd64.deb" 2>/dev/null || true
        wget -q "${PHP70_BASE}/php7.0_7.0.33-29+ubuntu16.04.1+deb.sury.org+1_all.deb" 2>/dev/null || true
        wget -q "${PHP70_BASE}/libapache2-mod-php7.0_7.0.33-29+ubuntu16.04.1+deb.sury.org+1_amd64.deb" 2>/dev/null || true

        if ls /tmp/php7.0*.deb 1> /dev/null 2>&1; then
            # Install dependencies first
            apt-get install -y php-common 2>/dev/null || true
            dpkg -i /tmp/php7.0*.deb 2>/dev/null || true
            apt-get install -f -y 2>/dev/null || true
            rm -f /tmp/php7.0*.deb
        fi
    fi

    # Install extensions that may use generic names on 18.04
    set +e
    apt-get install -y php7.0-geoip php-geoip 2>/dev/null || true
    apt-get install -y php7.0-imagick php-imagick 2>/dev/null || true
    apt-get install -y php7.0-memcache php-memcache 2>/dev/null || true
    apt-get install -y php7.0-memcached php-memcached 2>/dev/null || true
    apt-get install -y memcached 2>/dev/null || true
    set -e

    if ! command -v php7.0 &> /dev/null; then
        fail "PHP 7.0 não instalou no Ubuntu 18.04. Use Ubuntu 16.04 LTS."
    fi
else
    # Try adding ondrej PPA and hope for the best
    add-apt-repository ppa:ondrej/php -y > /dev/null 2>&1 || true
    apt-get update > /dev/null 2>&1 || true
    apt-get install -y php7.0 php7.0-dev php7.0-mcrypt php7.0-intl \
        php7.0-mbstring php7.0-zip php7.0-xml php7.0-gettext \
        php7.0-soap php7.0-mysql php7.0-geoip php7.0-curl \
        php7.0-imagick php7.0-sqlite3 php7.0-tidy \
        memcached php7.0-memcache php7.0-memcached \
        php-pear libapache2-mod-php7.0 2>&1 | tail -5
fi

update-alternatives --set php /usr/bin/php7.0 2>/dev/null || true
PHP_VER=$(php -v 2>/dev/null | head -1 | awk '{print $2}')
ok "PHP $PHP_VER instalado"

# Verify PHP 7.0.x
if [[ ! "$PHP_VER" == 7.0.* ]]; then
    fail "PHP $PHP_VER instalado, mas precisa de PHP 7.0.x (ionCube core encoded para 5.6)"
fi

# =========================================================================
# Phase 4: Web Servers
# =========================================================================

step "Instalando Nginx + Apache2..."
# Fix broken nginx from previous installs
if dpkg -l nginx-core 2>/dev/null | grep -qE '^(iF|iU|iHR)'; then
    warn "nginx-core com dpkg quebrado. Corrigindo..."
    dpkg --purge --force-remove-reinstreq nginx-core nginx 2>/dev/null || true
    apt-get -f install -y 2>/dev/null || true
fi
apt-get install -y nginx apache2 2>&1 | tail -5 || {
    warn "Falha no apt-get install nginx apache2. Tentando separado..."
    dpkg --purge --force-remove-reinstreq nginx nginx-core nginx-common 2>/dev/null || true
    apt-get -f install -y 2>/dev/null || true
    apt-get install -y nginx 2>&1 | tail -5 || warn "nginx falhou"
    apt-get install -y apache2 2>&1 | tail -5 || warn "apache2 falhou"
}
service nginx stop 2>/dev/null || true
service apache2 stop 2>/dev/null || true

if ! command -v nginx &> /dev/null; then
    fail "Nginx não instalou. Verifique: apt-get install -y nginx"
fi
if ! command -v apache2ctl &> /dev/null; then
    fail "Apache2 não instalou. Verifique: apt-get install -y apache2"
fi
ok "Nginx + Apache2 instalados"

# =========================================================================
# Phase 5: Phing
# =========================================================================

step "Instalando Phing 2.15.0..."
pear channel-discover pear.phing.info 2>/dev/null || true
pear install -f phing/phing-2.15.0 2>&1 || true

if ! command -v phing &> /dev/null; then
    warn "Phing não encontrado, tentando novamente..."
    pear install -f phing/phing-2.15.0 2>&1 || true
fi

if ! command -v phing &> /dev/null; then
    fail "Phing não instalou. Verifique php-pear."
fi
ok "Phing $(phing -version 2>/dev/null | awk '{print $2}')"

# =========================================================================
# Phase 6: Node.js
# =========================================================================

step "Instalando Node.js + npm..."
apt-get install -y nodejs npm 2>&1 | tail -5 || warn "npm install warning (pode ser OK)"
npm config set strict-ssl false 2>/dev/null || true
npm install -g npm@2.15.11 > /dev/null 2>&1 || true
if [ ! -e /usr/bin/node ] && [ -e /usr/bin/nodejs ]; then
    ln -s /usr/bin/nodejs /usr/bin/node
fi
ok "Node $(node --version 2>/dev/null)"

# =========================================================================
# Phase 7: MySQL
# =========================================================================

step "Instalando MySQL Server..."
export DEBIAN_FRONTEND=noninteractive
apt-get install -y mysql-server 2>&1 | tail -5 || fail "MySQL não instalou"

# Start MySQL (handle both systemd and non-systemd environments)
if command -v systemctl &> /dev/null && systemctl is-system-running &> /dev/null; then
    systemctl start mysql 2>/dev/null || true
else
    mkdir -p /var/run/mysqld && chown mysql:mysql /var/run/mysqld
    mysqld_safe &
    sleep 4
fi

if ! mysqladmin ping > /dev/null 2>&1 && ! mysqladmin -uroot ping > /dev/null 2>&1; then
    fail "MySQL não iniciou. Verifique os logs."
fi
ok "MySQL instalado e rodando"

step "Configurando MySQL..."

# Helper: run mysql as root, NEVER interactive (< /dev/null prevents "Enter password:" hang)
mysql_root() {
    mysql --batch -uroot "$@" < /dev/null
}
mysql_root_pass() {
    mysql --batch -uroot -p"${ROOTPASS}" "$@" < /dev/null
}

# Strategy: try multiple auth methods to gain root access
# 1. auth_socket (default on Ubuntu 16.04 when running as root)
# 2. With the password we want to set (idempotent re-run)
# 3. Empty password
# 4. Skip-grant-tables reset (last resort for unknown password)
MYSQL_OK=0
if mysql_root -e "SELECT 1;" > /dev/null 2>&1; then
    step "MySQL root via auth_socket OK"
    mysql_root -e "ALTER USER 'root'@'localhost' IDENTIFIED WITH mysql_native_password BY '${ROOTPASS}'; FLUSH PRIVILEGES;" 2>/dev/null && MYSQL_OK=1
elif mysql_root_pass -e "SELECT 1;" > /dev/null 2>&1; then
    step "MySQL root password já configurada corretamente"
    MYSQL_OK=1
elif mysql --batch -uroot -p'' -e "SELECT 1;" < /dev/null > /dev/null 2>&1; then
    step "MySQL root com senha vazia — configurando..."
    mysql --batch -uroot -p'' -e "ALTER USER 'root'@'localhost' IDENTIFIED WITH mysql_native_password BY '${ROOTPASS}'; FLUSH PRIVILEGES;" < /dev/null 2>/dev/null && MYSQL_OK=1
fi

if [ "$MYSQL_OK" -eq 0 ]; then
    warn "MySQL root com senha desconhecida — reset via skip-grant-tables..."
    # Stop MySQL
    if command -v systemctl &> /dev/null && systemctl is-system-running &> /dev/null; then
        systemctl stop mysql 2>/dev/null || true
    else
        mysqladmin shutdown 2>/dev/null || killall mysqld 2>/dev/null || true
    fi
    sleep 2

    # Start with skip-grant-tables
    mkdir -p /var/run/mysqld && chown mysql:mysql /var/run/mysqld
    mysqld_safe --skip-grant-tables --skip-networking &
    SKIP_PID=$!
    sleep 4

    if mysql --batch -uroot -e "FLUSH PRIVILEGES; ALTER USER 'root'@'localhost' IDENTIFIED WITH mysql_native_password BY '${ROOTPASS}'; FLUSH PRIVILEGES;" < /dev/null 2>/dev/null; then
        MYSQL_OK=1
        ok "MySQL root password resetada com sucesso"
    else
        warn "skip-grant-tables falhou — tentando UPDATE direto..."
        mysql --batch -uroot -e "FLUSH PRIVILEGES; UPDATE mysql.user SET authentication_string=PASSWORD('${ROOTPASS}'), plugin='mysql_native_password' WHERE User='root' AND Host='localhost'; FLUSH PRIVILEGES;" < /dev/null 2>/dev/null && MYSQL_OK=1
    fi

    # Stop skip-grant-tables MySQL and restart normally
    mysqladmin -uroot -p"${ROOTPASS}" shutdown < /dev/null 2>/dev/null || killall mysqld 2>/dev/null || true
    sleep 3
    if command -v systemctl &> /dev/null && systemctl is-system-running &> /dev/null; then
        systemctl start mysql 2>/dev/null || true
    else
        mkdir -p /var/run/mysqld && chown mysql:mysql /var/run/mysqld
        mysqld_safe &
        sleep 4
    fi
fi

if [ "$MYSQL_OK" -eq 0 ]; then
    fail "Não foi possível configurar MySQL root. Rode manualmente:\n  mysqld_safe --skip-grant-tables &\n  mysql -uroot -e \"ALTER USER 'root'@'localhost' IDENTIFIED WITH mysql_native_password BY 'SUA_SENHA'; FLUSH PRIVILEGES;\""
fi

# Verify root access works with the password
if ! mysql_root_pass -e "SELECT 1;" > /dev/null 2>&1; then
    fail "MySQL root password não funciona após configuração. Verifique manualmente."
fi
ok "MySQL root configurado"

# Create database and stalker user (all with < /dev/null to prevent prompts)
mysql_root_pass -e "CREATE DATABASE IF NOT EXISTS stalker_db;" 2>/dev/null
mysql_root_pass -e "CREATE USER 'stalker'@'localhost' IDENTIFIED BY '${STALKERPASS}';" 2>/dev/null || true
mysql_root_pass -e "GRANT ALL ON stalker_db.* TO 'stalker'@'localhost' WITH GRANT OPTION;" 2>/dev/null
mysql_root_pass -e "ALTER USER 'stalker'@'localhost' IDENTIFIED WITH mysql_native_password BY '${STALKERPASS}';" 2>/dev/null
mysql_root_pass -e "FLUSH PRIVILEGES;" 2>/dev/null

# Verify stalker user works
if mysql --batch -ustalker -p"${STALKERPASS}" -e "SELECT 1;" < /dev/null > /dev/null 2>&1; then
    ok "MySQL stalker user OK"
else
    warn "MySQL stalker user auth failed — verificar manualmente"
fi

grep -q 'sql_mode=""' /etc/mysql/mysql.conf.d/mysqld.cnf 2>/dev/null || \
    echo 'sql_mode=""' >> /etc/mysql/mysql.conf.d/mysqld.cnf
grep -q 'default_authentication_plugin=mysql_native_password' /etc/mysql/mysql.conf.d/mysqld.cnf 2>/dev/null || \
    echo 'default_authentication_plugin=mysql_native_password' >> /etc/mysql/mysql.conf.d/mysqld.cnf

# Restart MySQL to apply sql_mode (MUST be before Phing — migrations fail with strict mode)
if command -v systemctl &> /dev/null && systemctl is-system-running &> /dev/null; then
    systemctl restart mysql 2>/dev/null || true
else
    mysqladmin -uroot -p"${ROOTPASS}" shutdown < /dev/null 2>/dev/null || true
    sleep 2
    mkdir -p /var/run/mysqld && chown mysql:mysql /var/run/mysqld
    mysqld_safe &
    sleep 4
fi

# Verify sql_mode is applied
SQL_MODE=$(mysql_root_pass -Nse "SELECT @@sql_mode;" 2>/dev/null)
if [ -z "$SQL_MODE" ]; then
    ok "MySQL configurado (sql_mode vazio — OK)"
else
    warn "MySQL sql_mode='$SQL_MODE' — pode causar problemas no Phing"
fi

# =========================================================================
# Phase 8: PHP Config
# =========================================================================

step "Configurando PHP..."
sed -i 's/short_open_tag = Off/short_open_tag = On/g' /etc/php/7.0/apache2/php.ini
grep -q 'extension=geoip.so' /etc/php/7.0/apache2/php.ini 2>/dev/null || \
    echo 'extension=geoip.so' >> /etc/php/7.0/apache2/php.ini
a2dismod mpm_event > /dev/null 2>&1 || true
a2enmod php7.0 > /dev/null 2>&1 || true
phpenmod mcrypt > /dev/null 2>&1 || true
a2enmod rewrite > /dev/null 2>&1 || true
ok "PHP configurado"

# =========================================================================
# Phase 9: Download Ministra
# =========================================================================

step "Baixando Ministra 5.6.10 (~78MB)..."
cd /var/www/html/

if [ -d "stalker_portal" ]; then
    warn "stalker_portal/ já existe, usando existente"
elif [ -f "$MINISTRA_ZIP" ]; then
    ok "Zip já existe"
else
    DOWNLOADED=0
    for url in "${MINISTRA_URLS[@]}"; do
        step "Tentando: $url"
        if wget --timeout=60 --tries=3 --no-check-certificate -q "$url" -O "$MINISTRA_ZIP" 2>/dev/null; then
            if [ -s "$MINISTRA_ZIP" ]; then
                DOWNLOADED=1
                ok "Download completo"
                break
            fi
        fi
        warn "Falhou, tentando próximo..."
        rm -f "$MINISTRA_ZIP"
    done
    if [ "$DOWNLOADED" -eq 0 ]; then
        fail "Download falhou em todas as URLs. Baixe manualmente o ministra-5.6.10.zip para /var/www/html/ e rode o script novamente."
    fi
fi

if [ -f "$MINISTRA_ZIP" ] && [ ! -d "stalker_portal" ]; then
    # Verify zip integrity before extracting
    if ! unzip -t "$MINISTRA_ZIP" > /dev/null 2>&1; then
        warn "Zip corrompido. Re-baixando..."
        rm -f "$MINISTRA_ZIP"
        DOWNLOADED=0
        for url in "${MINISTRA_URLS[@]}"; do
            step "Tentando: $url"
            if wget --timeout=60 --tries=3 --no-check-certificate -q "$url" -O "$MINISTRA_ZIP" 2>/dev/null; then
                if [ -s "$MINISTRA_ZIP" ] && unzip -t "$MINISTRA_ZIP" > /dev/null 2>&1; then
                    DOWNLOADED=1
                    ok "Download completo"
                    break
                fi
            fi
            warn "Falhou, tentando próximo..."
            rm -f "$MINISTRA_ZIP"
        done
        [ "$DOWNLOADED" -eq 0 ] && fail "Download falhou. Baixe manualmente ministra-5.6.10.zip para /var/www/html/"
    fi
    step "Extraindo..."
    if ! unzip -o "$MINISTRA_ZIP" 2>&1 | tail -3; then
        fail "Falha ao extrair $MINISTRA_ZIP"
    fi
    rm -f "$MINISTRA_ZIP"
    ok "Extraído"
fi

[ ! -d "stalker_portal" ] && fail "stalker_portal/ não encontrado. Zip ausente ou corrompido."

# index.php redirect
rm -f /var/www/html/index.html /var/www/html/index.nginx-debian.html
cat > /var/www/html/index.php << 'PHPEOF'
<?php
header("Location:stalker_portal/c/");
?>
PHPEOF
ok "index.php criado"

# =========================================================================
# Phase 10: Apache2 Config (embedded)
# =========================================================================

step "Configurando Apache2 (porta 88)..."
rm -f /etc/apache2/sites-enabled/*

cat > /etc/apache2/sites-enabled/000-default.conf << 'EOF'
<VirtualHost *:88>
    ServerAdmin webmaster@localhost
    DocumentRoot /var/www/html

    <Directory /var/www/html/stalker_portal/>
        Options -Indexes -MultiViews
        AllowOverride ALL
        Require all granted
    </Directory>

    ErrorLog ${APACHE_LOG_DIR}/error.log
    CustomLog ${APACHE_LOG_DIR}/access.log combined
</VirtualHost>
EOF

cat > /etc/apache2/ports.conf << 'EOF'
Listen 88

<IfModule ssl_module>
    Listen 443
</IfModule>

<IfModule mod_gnutls.c>
    Listen 443
</IfModule>
EOF

ok "Apache2 configurado"

# =========================================================================
# Phase 11: Nginx Config (embedded)
# =========================================================================

step "Configurando Nginx (porta 80 → proxy 88)..."

cat > /etc/nginx/sites-available/default << 'EOF'
server {
    listen       80;
    server_name  _;

    location / {
        proxy_pass http://127.0.0.1:88;
        proxy_set_header Host $http_host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_redirect http://127.0.0.1:88/ /;
    }

    location ~* \.(htm|html|jpeg|jpg|gif|png|css|js)$ {
        root /var/www/html;
        expires 30d;
    }
}
EOF

ok "Nginx configurado"

# =========================================================================
# Phase 12: Start Web Servers
# =========================================================================

step "Iniciando Apache2 & Nginx..."
service apache2 restart 2>/dev/null || true
service nginx restart 2>/dev/null || true
ok "Web servers rodando"

# =========================================================================
# Phase 13: Pre-build Config
# =========================================================================

step "Preparando build..."

# Smart Launcher
mkdir -p /var/www/.npm
chown www-data:www-data /var/www/.npm
chmod 755 /var/www/.npm

# Composer fix: build.xml downloads composer.deploy.phar from getcomposer.org
# but that fails on Ubuntu 16.04 (SSL cert issues). Use the bundled composer.phar instead.
cd /var/www/html/stalker_portal/deploy
if [ -f composer/composer.phar ] && [ ! -f composer/composer.deploy.phar ]; then
    cp composer/composer.phar composer/composer.deploy.phar
    ok "composer.deploy.phar criado a partir do bundled composer.phar"
fi

# Disable composer SSL (Ubuntu 16.04 CA certs are too old for packagist.org)
php composer/composer.deploy.phar config -g disable-tls true 2>/dev/null || true
php composer/composer.deploy.phar config -g secure-http false 2>/dev/null || true

# Pin composer version in build.xml to prevent self-update issues
sed -i 's|--filename=composer.deploy.phar"|--filename=composer.deploy.phar --version=1.9.1"|g' build.xml 2>/dev/null || true
# Replace self-update with harmless --version (can't use && in XML)
sed -i 's|composer.deploy.phar self-update.*"|composer.deploy.phar --version"|g' build.xml 2>/dev/null || true

# custom.ini
cat > /var/www/html/stalker_portal/server/custom.ini << 'EOF'
default_stb_status = 0
auto_add_stb = false
auth_url = http://localhost/stalker_portal/server/tools/auth_simple.php
enable_service_button = true
display_menu_after_loading = true
enable_m3u_file = false
tv_tmp_link_ttl = 5
EOF

# config.ini - set stalker DB password
# Use awk to safely handle special characters in passwords
awk -v pass="$STALKERPASS" '/^mysql_pass = 1$/ && !done {sub(/mysql_pass = 1/, "mysql_pass = " pass); done=1} {print}' \
    /var/www/html/stalker_portal/server/config.ini > /tmp/config.ini.tmp && \
    mv /tmp/config.ini.tmp /var/www/html/stalker_portal/server/config.ini

# build.xml - inject root password temporarily for timezone import
sed -i "s|mysql -u root -p mysql|mysql -u root -p${ROOTPASS} mysql|g" \
    /var/www/html/stalker_portal/deploy/build.xml

ok "Build preparado"

# =========================================================================
# Phase 14: Phing Build
# =========================================================================

step "Iniciando memcached (necessário para Phing)..."
service memcached start 2>/dev/null || true
ok "Memcached iniciado"

step "Executando Phing build (pode demorar alguns minutos)..."
git config --global http.sslVerify "false"
cd /var/www/html/stalker_portal/deploy
phing 2>&1 | tee /tmp/phing_output.log | tail -20
PHING_EXIT=${PIPESTATUS[0]}

# Cleanup: remove root password from build.xml
git config --global --unset http.sslVerify 2>/dev/null || true
sed -i "s|mysql -u root -p${ROOTPASS} mysql|mysql -u root -p mysql|g" \
    /var/www/html/stalker_portal/deploy/build.xml

if [ "$PHING_EXIT" -ne 0 ]; then
    warn "Phing build retornou exit code $PHING_EXIT"
    warn "Log completo em /tmp/phing_output.log"
    if grep -q "BUILD FAILED" /tmp/phing_output.log 2>/dev/null; then
        grep -A2 "BUILD FAILED" /tmp/phing_output.log
    fi
fi
ok "Phing build concluído"

# Ensure ionCube loader is configured (Phing does this, but as fallback)
if ! php -m 2>/dev/null | grep -qi ioncube; then
    step "Configurando ionCube loader manualmente..."
    ARCH=$(uname -m)
    if [ "$ARCH" = "x86_64" ]; then
        IONCUBE_DIR="/var/www/html/stalker_portal/deploy/src/ioncube/64"
    else
        IONCUBE_DIR="/var/www/html/stalker_portal/deploy/src/ioncube/32"
    fi
    LOADER="$IONCUBE_DIR/ioncube_loader_lin_7.0.so"
    if [ -f "$LOADER" ]; then
        echo "zend_extension = $LOADER" > /etc/php/7.0/mods-available/ioncube.ini
        ln -sf /etc/php/7.0/mods-available/ioncube.ini /etc/php/7.0/apache2/conf.d/00-ioncube.ini 2>/dev/null || true
        ln -sf /etc/php/7.0/mods-available/ioncube.ini /etc/php/7.0/cli/conf.d/00-ioncube.ini 2>/dev/null || true
        # Copy core files
        cp -r /var/www/html/stalker_portal/deploy/src/core/56/* /var/www/html/stalker_portal/ 2>/dev/null || true
        service apache2 restart 2>/dev/null || true
        ok "ionCube loader configurado"
    else
        warn "ionCube loader não encontrado em $LOADER"
    fi
fi

# Run migrations if Phing failed (DB tables missing)
TABLE_COUNT=$(mysql --batch -uroot -p"${ROOTPASS}" -Nse "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='stalker_db';" < /dev/null 2>/dev/null || echo "0")
if [ "$TABLE_COUNT" -lt 100 ]; then
    step "Rodando migrations manualmente (Phing pode não ter completado)..."
    cd /var/www/html/stalker_portal
    php admin/bin/console mtv:migrations:upgrade --no-interaction 2>&1 | tail -3
    php admin/bin/console mtv:migrations:deploy --no-interaction 2>&1 | tail -3
    ok "Migrations concluídas"
fi

# Fix: OAuth/API v3 needs Psr\Container and Symfony from admin/vendor
# The ionCube core loads before the Ministra autoloader, so we prepend it
step "Configurando autoloader para API OAuth..."
php -r '
$code = chr(60) . "?php\n";
$code .= "require_once " . chr(39) . "/var/www/html/stalker_portal/admin/vendor/autoload.php" . chr(39) . ";\n";
file_put_contents("/var/www/html/stalker_portal/vendor/psr_prepend.php", $code);
'
echo "auto_prepend_file = /var/www/html/stalker_portal/vendor/psr_prepend.php" > /etc/php/7.0/apache2/conf.d/99-ministra-prepend.ini
ok "Autoloader OAuth configurado"

# =========================================================================
# Phase 15: Permissions
# =========================================================================

step "Ajustando permissões..."
chown -R www-data:www-data /var/www/html/stalker_portal/
find /var/www/html/stalker_portal/ -type d -exec chmod 755 {} \;
find /var/www/html/stalker_portal/ -type f -exec chmod 644 {} \;
chmod +x /var/www/html/stalker_portal/storage/tvarchive.sh 2>/dev/null || true
ok "Permissões OK"

# =========================================================================
# Phase 16: Final Restart & Health Check
# =========================================================================

step "Restart final..."
if command -v systemctl &> /dev/null && systemctl is-system-running &> /dev/null; then
    systemctl restart mysql apache2 nginx memcached 2>/dev/null || true
else
    service apache2 restart 2>/dev/null || true
    service nginx restart 2>/dev/null || true
    service memcached restart 2>/dev/null || true
fi
ok "Serviços reiniciados"

step "Health check..."
HEALTH_OK=true

# MySQL
if mysqladmin -uroot -p"${ROOTPASS}" ping < /dev/null > /dev/null 2>&1; then
    ok "MySQL:     RUNNING"
else
    warn "MySQL:     NOT RUNNING"
    HEALTH_OK=false
fi

# Apache
if curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:88/ 2>/dev/null | grep -qE "200|302|301"; then
    ok "Apache2:   RUNNING (porta 88)"
else
    warn "Apache2:   NOT RESPONDING on 88"
    HEALTH_OK=false
fi

# Nginx
if curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:80/ 2>/dev/null | grep -qE "200|302|301|502"; then
    ok "Nginx:     RUNNING (porta 80)"
else
    warn "Nginx:     NOT RESPONDING on 80"
    HEALTH_OK=false
fi

# PHP
PHP_VER=$(php -v 2>/dev/null | head -1 | awk '{print $2}')
if [[ "$PHP_VER" == 7.0.* ]]; then
    ok "PHP:       $PHP_VER"
else
    warn "PHP:       $PHP_VER (esperado 7.0.x)"
    HEALTH_OK=false
fi

# ionCube
if php -m 2>/dev/null | grep -qi ioncube; then
    ok "ionCube:   LOADED"
else
    warn "ionCube:   NOT LOADED (Phing deveria ter configurado)"
    HEALTH_OK=false
fi

# =========================================================================
# Phase 17: Save Credentials
# =========================================================================

CREDS_FILE="/root/ministra_credentials.txt"
SERVER_IP=$(hostname -I 2>/dev/null | awk '{print $1}' || echo "localhost")
END_TIME=$(date +%s)
ELAPSED=$(( END_TIME - START_TIME ))
MINUTES=$(( ELAPSED / 60 ))
SECONDS_REM=$(( ELAPSED % 60 ))

cat > "$CREDS_FILE" << CREDSEOF
#########################################################################
# Ministra TV Platform 5.6.10 — Credenciais
# Instalado em: $(date '+%Y-%m-%d %H:%M:%S')
# Instalador:   Ministra Automated Installer
#########################################################################

Admin Panel:  http://${SERVER_IP}/stalker_portal/server/adm/
Classic UI:   http://${SERVER_IP}/stalker_portal/c/

Admin Login:  admin / 1

MySQL Root:     root / ${ROOTPASS}
MySQL Stalker:  stalker / ${STALKERPASS}

Portas:
  Nginx:     80  (proxy frontend)
  Apache2:   88  (backend PHP)
  MySQL:     3306
  Memcached: 11211

Timezone: ${TIMEZONE}
PHP:      ${PHP_VER}
OS:       Ubuntu ${OS_VERSION}

#########################################################################
CREDSEOF

chmod 600 "$CREDS_FILE"

# =========================================================================
# Done
# =========================================================================

echo ""
echo -e "${BOLD}#########################################################################${NC}"
echo ""
if [ "$HEALTH_OK" = true ]; then
    echo -e "${GREEN}${BOLD}  Ministra TV Platform 5.6.10 instalado com sucesso!${NC}"
else
    echo -e "${YELLOW}${BOLD}  Instalação concluída com avisos (verifique acima)${NC}"
fi
echo ""
echo "  Admin Panel:  http://${SERVER_IP}/stalker_portal/server/adm/"
echo "  Classic UI:   http://${SERVER_IP}/stalker_portal/c/"
echo "  API:          http://${SERVER_IP}/stalker_portal/api/"
echo ""
echo "  Login admin:  admin / 1"
echo ""
echo -e "  MySQL root:     root / ${BOLD}${ROOTPASS}${NC}"
echo -e "  MySQL stalker:  stalker / ${BOLD}${STALKERPASS}${NC}"
echo ""
echo "  Tempo: ${MINUTES}m ${SECONDS_REM}s"
echo ""
echo -e "  Credenciais em: ${BOLD}${CREDS_FILE}${NC}"
echo ""
echo -e "${YELLOW}  TROQUE A SENHA ADMIN (admin/1) IMEDIATAMENTE!${NC}"
echo ""
echo -e "${BOLD}#########################################################################${NC}"
echo "  Installed by Ministra Automated Installer"
echo ""
