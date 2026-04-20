# Ministra TV Platform 5.6.10 — Automated Installer

Fully automated, zero-interaction installer for **Ministra TV Platform 5.6.10** (formerly Stalker Middleware) on Ubuntu 16.04 LTS.

## About

Ministra (formerly Stalker Middleware) is an IPTV/OTT platform by Infomir for managing set-top box middleware (MAG, STB). Version 5.6.10 is the last self-hosted release available (Nov 2022).

**Stack:** Nginx (reverse proxy :80) → Apache2 (PHP backend :88) → MySQL 5.7 → PHP 7.0 + ionCube

## Requirements

| Requirement | Minimum |
|-------------|---------|
| **OS** | Ubuntu 16.04 LTS (recommended) or 18.04 LTS |
| **RAM** | 2 GB (4 GB recommended) |
| **Disk** | 10 GB free |
| **Access** | root |
| **Network** | Internet access (for package downloads) |

> **Important:** Ministra's core uses ionCube PHP encoder which **only supports up to PHP 7.4**. PHP 8.x **does not work**. Ubuntu 16.04 is the best choice as it has native PHP 7.0 via PPA.

---

## Option 1: Docker (Recommended)

Pre-built image with everything installed. Just run:

```bash
# Pull pre-built image
docker pull ghcr.io/opastorello/ministra-installer:5.6.10

# Run
docker run -d --name ministra -p 80:80 -p 88:88 ghcr.io/opastorello/ministra-installer:5.6.10

# View credentials
docker logs ministra
```

Or build locally:

```bash
git clone https://github.com/opastorello/ministra-installer.git
cd ministra-installer
docker build -t ministra .
docker run -d --name ministra -p 80:80 -p 88:88 ministra
```

### Docker Compose

```yaml
version: '3'
services:
  ministra:
    image: ghcr.io/opastorello/ministra-installer:5.6.10
    ports:
      - "80:80"
      - "88:88"
    restart: unless-stopped
```

---

## Option 2: Direct VPS Install

```bash
# 1. Download the script
wget https://raw.githubusercontent.com/opastorello/ministra-installer/main/install.sh

# 2. Run as root
sudo bash install.sh
```

Zero interaction. The script does everything automatically in ~10 minutes.

### Parameters

```bash
sudo bash install.sh [--rootpass PASSWORD] [--stalkerpass PASSWORD] [--timezone TIMEZONE]
```

| Parameter | Description | Default |
|-----------|-------------|---------|
| `--rootpass` | MySQL root password | Auto-generated (16 chars) |
| `--stalkerpass` | MySQL stalker password | Auto-generated (16 chars) |
| `--timezone` | Server timezone | America/Sao_Paulo |

### Examples

```bash
# Custom passwords
sudo bash install.sh --rootpass MyRootPass --stalkerpass MyStalkerPass

# Full custom
sudo bash install.sh --rootpass S3cur3P4ss --stalkerpass Stk3r123 --timezone Europe/London
```

---

## What the script does

1. **Detects OS** — Validates Ubuntu 16.04 or 18.04
2. **Installs dependencies** — PHP 7.0, Apache2, Nginx, MySQL 5.7, Memcached, Node.js, Phing
3. **Configures MySQL** — Creates `stalker_db` database, `stalker` user, sets up auth
4. **Downloads Ministra 5.6.10** — From official server (with GitHub fallback)
5. **Configures web servers** — Nginx as reverse proxy (port 80), Apache2 as backend (port 88)
6. **Installs ionCube Loader** — Required for the protected core
7. **Runs Phing build** — Composer install, DB migrations, init_apps
8. **Creates psr_prepend.php** — ionCube + Symfony autoloader compatibility
9. **Sets permissions** — www-data ownership on all required directories
10. **Health check** — Verifies all services at the end

## After Installation

### Access

| Resource | URL |
|----------|-----|
| **Admin Panel** | `http://YOUR_IP/stalker_portal/server/adm/` |
| **Classic UI** | `http://YOUR_IP/stalker_portal/c/` |
| **API** | `http://YOUR_IP/stalker_portal/api/` |

### Default login

- **User:** `admin`
- **Password:** `1`

> **CHANGE THE ADMIN PASSWORD IMMEDIATELY** after installation!

### MySQL Credentials

Passwords are automatically saved to:
```
/root/ministra_credentials.txt
```

## Safe Re-run

The script is **idempotent** — it can be safely re-run after partial failures:

- Detects already configured MySQL and reuses credentials
- Skips download if zip already exists (checks integrity)
- Skips extraction if `stalker_portal/` already exists
- Skips Phing if database tables already exist
- Recovers passwords from previous install via `/root/ministra_credentials.txt`

```bash
# Safe to re-run at any time
sudo bash install.sh
```

## Troubleshooting

### Nginx won't start
```bash
nginx -t
/etc/init.d/nginx restart
cat /var/log/nginx/error.log
```

### HTTP 500 on admin
```bash
ls -la /var/www/html/stalker_portal/vendor/psr_prepend.php
php -m | grep ionCube
tail -50 /var/log/apache2/error.log
```

### MySQL won't connect
```bash
cat /root/ministra_credentials.txt
mysql -uroot -p<PASSWORD> -e "SHOW DATABASES;"
```

### Phing failed
```bash
cat /tmp/phing_output.log
sudo bash install.sh   # safe to re-run
```

## Ministra Structure

```
/var/www/html/stalker_portal/
├── admin/          # Admin panel (PHP/Twig)
├── api/            # REST API
├── server/         # PHP backend
│   ├── config.ini  # Main configuration
│   └── custom.ini  # Custom PHP settings
├── deploy/         # Build system (Phing/Composer)
│   └── src/core/56/  # ionCube core (217 protected files)
├── c/              # Classic UI (STB)
└── core.lic        # ionCube license
```

## Compatibility

| Ubuntu | Status | Notes |
|--------|--------|-------|
| 16.04 LTS | Recommended | PHP 7.0 via PPA, native support |
| 18.04 LTS | Works | PHP 7.0 via ondrej PPA |
| 20.04+ | Not supported | PHP 7.0 unavailable, ionCube incompatible |

## License

This script is provided "as-is", without warranties. Use at your own risk.
Ministra TV Platform is property of Infomir.
