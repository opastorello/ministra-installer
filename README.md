# Ministra TV Platform 5.6.10 — Instalador Automatizado

Instalador 100% automatizado para **Ministra TV Platform 5.6.10** (ex-Stalker Middleware) em Ubuntu 16.04 LTS.

## Sobre

Ministra (anteriormente Stalker Middleware) é uma plataforma IPTV/OTT da Infomir para gerenciamento de middleware de set-top boxes (MAG, STB). A versão 5.6.10 é a última versão self-hosted disponível (Nov 2022).

**Stack:** Nginx (reverse proxy :80) → Apache2 (PHP backend :88) → MySQL 5.7 → PHP 7.0 + ionCube

## Requisitos

| Requisito | Mínimo |
|-----------|--------|
| **OS** | Ubuntu 16.04 LTS (recomendado) ou 18.04 LTS |
| **RAM** | 2 GB (4 GB recomendado) |
| **Disco** | 10 GB livres |
| **Acesso** | root |
| **Rede** | Acesso à internet (para download de pacotes) |

> **Importante:** O core do Ministra usa ionCube PHP encoder que **só suporta até PHP 7.4**. PHP 8.x **não funciona**. Ubuntu 16.04 é a melhor opção por ter PHP 7.0 nativo via PPA.

---

## Opção 1: Docker (Recomendado)

Imagem pronta com tudo instalado. Só rodar:

```bash
# Puxar imagem pronta
docker pull ghcr.io/opastorello/ministra-installer:5.6.10

# Rodar
docker run -d --name ministra -p 80:80 -p 88:88 ghcr.io/opastorello/ministra-installer:5.6.10

# Ver credenciais
docker logs ministra
```

Ou buildar localmente:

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

## Opção 2: Instalação Direta no VPS

```bash
# 1. Baixar o script
wget https://raw.githubusercontent.com/opastorello/ministra-installer/main/install.sh

# 2. Executar como root
sudo bash install.sh
```

Zero interação. O script faz tudo sozinho em ~10 minutos.

### Parâmetros

```bash
sudo bash install.sh [--rootpass SENHA] [--stalkerpass SENHA] [--timezone TIMEZONE]
```

| Parâmetro | Descrição | Padrão |
|-----------|-----------|--------|
| `--rootpass` | Senha MySQL root | Auto-gerada (16 chars) |
| `--stalkerpass` | Senha MySQL stalker | Auto-gerada (16 chars) |
| `--timezone` | Timezone do servidor | America/Sao_Paulo |

### Exemplos

```bash
# Senhas customizadas
sudo bash install.sh --rootpass MinhaSenhaRoot --stalkerpass MinhaSenhaStalker

# Tudo customizado
sudo bash install.sh --rootpass S3nh4F0rt3 --stalkerpass Stk3r123 --timezone America/Fortaleza
```

---

## O que o script faz

1. **Detecta OS** — Verifica Ubuntu 16.04 ou 18.04
2. **Instala dependências** — PHP 7.0, Apache2, Nginx, MySQL 5.7, Memcached, Node.js, Phing
3. **Configura MySQL** — Cria banco `stalker_db`, usuário `stalker`, configura auth
4. **Baixa Ministra 5.6.10** — Do servidor oficial (com fallback para GitHub)
5. **Configura web servers** — Nginx como reverse proxy (porta 80), Apache2 como backend (porta 88)
6. **Instala ionCube Loader** — Necessário para o core protegido
7. **Executa Phing build** — Composer install, migrations, init_apps
8. **Cria psr_prepend.php** — Compatibilidade ionCube + Symfony autoloader
9. **Ajusta permissões** — www-data em todos os diretórios necessários
10. **Health check** — Verifica todos os serviços no final

## Após a Instalação

### Acessos

| Recurso | URL |
|---------|-----|
| **Admin Panel** | `http://SEU_IP/stalker_portal/server/adm/` |
| **Classic UI** | `http://SEU_IP/stalker_portal/c/` |
| **API** | `http://SEU_IP/stalker_portal/api/` |

### Login padrão

- **Usuário:** `admin`
- **Senha:** `1`

> **TROQUE A SENHA ADMIN IMEDIATAMENTE** após a instalação!

### Credenciais MySQL

As senhas são salvas automaticamente em:
```
/root/ministra_credentials.txt
```

## Re-execução Segura

O script é **idempotente** — pode ser executado novamente após falhas parciais:

- Detecta MySQL já configurado e reutiliza credenciais
- Pula download se o zip já existe (verifica integridade)
- Pula extração se `stalker_portal/` já existe
- Pula Phing se as tabelas do banco já existem
- Recupera senhas de instalação anterior de `/root/ministra_credentials.txt`

```bash
# Seguro re-executar a qualquer momento
sudo bash install.sh
```

## Troubleshooting

### Nginx não inicia
```bash
nginx -t
/etc/init.d/nginx restart
cat /var/log/nginx/error.log
```

### HTTP 500 no admin
```bash
ls -la /var/www/html/stalker_portal/vendor/psr_prepend.php
php -m | grep ionCube
tail -50 /var/log/apache2/error.log
```

### MySQL não conecta
```bash
cat /root/ministra_credentials.txt
mysql -uroot -p<SENHA> -e "SHOW DATABASES;"
```

### Phing falhou
```bash
cat /tmp/phing_output.log
sudo bash install.sh   # seguro re-executar
```

## Estrutura do Ministra

```
/var/www/html/stalker_portal/
├── admin/          # Painel administrativo (PHP/Twig)
├── api/            # API REST
├── server/         # Backend PHP
│   ├── config.ini  # Configuração principal
│   └── custom.ini  # Configurações PHP customizadas
├── deploy/         # Build system (Phing/Composer)
│   └── src/core/56/  # Core ionCube (217 arquivos protegidos)
├── c/              # Interface Classic (STB)
└── core.lic        # Licença ionCube
```

## Compatibilidade

| Ubuntu | Status | Notas |
|--------|--------|-------|
| 16.04 LTS | Recomendado | PHP 7.0 via PPA, suporte nativo |
| 18.04 LTS | Funciona | PHP 7.0 via PPA ondrej |
| 20.04+ | Não suportado | PHP 7.0 indisponível, ionCube incompatível |

## Licença

Este script é fornecido "como está" (as-is), sem garantias. Use por sua conta e risco.
Ministra TV Platform é propriedade da Infomir.
