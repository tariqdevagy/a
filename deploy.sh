#!/usr/bin/env bash
set -Eeuo pipefail

# =============================================================================
# AYM Trade SaaS — Deploy Script (Production) — v1.0
# COD AYM — Multi-Tenant ERP Platform
# =============================================================================
# Usage:
#   sudo bash deploy.sh                    # Deploy / update
#   sudo bash deploy.sh --fresh            # Fresh install (drops DB!)
#   sudo bash deploy.sh --skip-build       # Skip npm build
#   sudo DOMAIN=aymtrade.com bash deploy.sh
#   sudo REDIS_URL=redis://localhost:6379 bash deploy.sh
#
# Requirements:
#   - CyberPanel with OpenLiteSpeed
#   - Redis (BullMQ + caching)
#   - PostgreSQL 16
#   - Wildcard SSL cert: *.aymtrade.com
#
# Single shared database for all tenants (company_id isolation)
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()  { echo -e "${GREEN}  [OK] $1${NC}"; }
log_step()  { echo -e "${YELLOW}  >> $1${NC}"; }
log_warn()  { echo -e "${YELLOW}  [!] $1${NC}"; }
log_error() { echo -e "${RED}  [ERR] $1${NC}" >&2; }
log_title() { echo -e "\n${BLUE}--- $1 ---${NC}\n"; }

# ─── Parse Arguments ─────────────────────────────────────────────────────────

FRESH_INSTALL=false
SKIP_BUILD=false

for arg in "$@"; do
  case $arg in
    --fresh)       FRESH_INSTALL=true ;;
    --skip-build)  SKIP_BUILD=true ;;
    --help)
      echo "AYM Trade SaaS - Deploy Script v1.0"
      echo "Usage: sudo bash deploy.sh [OPTIONS]"
      echo "  --fresh         Fresh install (drops DB, seeds superadmin)"
      echo "  --skip-build    Skip npm build"
      exit 0 ;;
  esac
done

if [ "$(id -u)" -ne 0 ]; then
  log_error "Run as root: sudo bash deploy.sh"
  exit 1
fi

# ─── Configuration ──────────────────────────────────────────────────────────

APP_NAME="aymtrade"
APP_DIR="/opt/aymtrade"
LOG_DIR="/var/log/aymtrade"
BACKUP_DIR="/opt/backups/aymtrade"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
APP_PORT="${APP_PORT:-3000}"
PM2_APP_NAME="aymtrade"
PM2_WORKER_NAME="aymtrade-worker"

# Database — single shared DB for all tenants
DB_NAME="aymtrade_db"
DB_USER="aymtrade_user"
DB_PASS=""
DB_HOST="localhost"
DB_PORT=5432

sql_escape() { printf '%s' "$1" | sed "s/'/''/g"; }

# Read password from existing .env
if [ "${FRESH_INSTALL}" = true ]; then
  DB_PASS="${DB_PASSWORD:-$(openssl rand -base64 32 | tr -cd 'A-Za-z0-9' | head -c 32)}"
else
  ENV_FILE_CHECK="${APP_DIR}/.env.production"
  if [ -f "${ENV_FILE_CHECK}" ]; then
    _RAW_URL=$(grep "^DATABASE_URL=" "${ENV_FILE_CHECK}" 2>/dev/null | cut -d'=' -f2- | sed "s/[\"']//g" | xargs)
    if [ -n "${_RAW_URL}" ]; then
      DB_PASS=$(printf '%s' "${_RAW_URL}" | cut -d'@' -f1 | cut -d':' -f3 | xargs)
    fi
  fi
  if [ -z "${DB_PASS}" ]; then
    DB_PASS="${DB_PASSWORD:-$(openssl rand -base64 32 | tr -cd 'A-Za-z0-9' | head -c 32)}"
  fi
fi

REDIS_PASSWORD="${REDIS_PASSWORD:-MJXQbPVRpwBBQJoUIs8ENKdyjjAzZChV5dLIet0v}"
REDIS_URL="${REDIS_URL:-redis://:${REDIS_PASSWORD}@localhost:6379}"

TOTAL_RAM_KB=$(grep MemTotal /proc/meminfo 2>/dev/null | awk '{print $2}' || echo "0")
TOTAL_RAM_GB=$(( TOTAL_RAM_KB / 1024 / 1024 ))
if [ "${TOTAL_RAM_GB}" -ge 16 ]; then BUILD_MEMORY="8192"
elif [ "${TOTAL_RAM_GB}" -ge 8 ]; then BUILD_MEMORY="4096"
elif [ "${TOTAL_RAM_GB}" -ge 4 ]; then BUILD_MEMORY="3072"
else BUILD_MEMORY="2048"; fi

export NODE_OPTIONS="--max-old-space-size=${BUILD_MEMORY}"

log_title "AYM Trade SaaS — ${APP_NAME}"
log_info "App Dir:  ${APP_DIR}"
log_info "Port:     ${APP_PORT}"
log_info "Database: ${DB_NAME} (shared multi-tenant)"
log_info "RAM:      ${TOTAL_RAM_GB}GB (build heap: ${BUILD_MEMORY}MB)"

# ─── Step 1: Prerequisites ────────────────────────────────────────────────────

log_title "Step 1: Prerequisites"

NODE_MAJOR="22"
NODE_VER=$(node -v 2>/dev/null || echo "none")
NODE_MAJOR_INSTALLED=$(echo "${NODE_VER#v}" | cut -d'.' -f1)

if [ "${NODE_MAJOR_INSTALLED}" != "${NODE_MAJOR}" ]; then
  log_step "Installing Node.js ${NODE_MAJOR}..."
  if command -v nvm &>/dev/null; then
    source /root/.nvm/nvm.sh 2>/dev/null || true
    nvm install ${NODE_MAJOR} && nvm use ${NODE_MAJOR} && nvm alias default ${NODE_MAJOR}
  else
    curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash -
    apt-get install -y nodejs
  fi
  log_info "Node.js $(node -v)"
else
  log_info "Node.js ${NODE_VER}"
fi

if ! command -v psql &>/dev/null; then
  log_step "Installing PostgreSQL 16..."
  apt-get install -y wget gnupg2 lsb-release ca-certificates 2>/dev/null
  sh -c 'echo "deb http://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" > /etc/apt/sources.list.d/pgdg.list' 2>/dev/null || true
  wget --quiet -O - https://www.postgresql.org/media/keys/ACCC4CF8.asc | apt-key add - 2>/dev/null || true
  apt-get update -qq && apt-get install -y postgresql-16 postgresql-client-16
  systemctl enable postgresql && systemctl start postgresql
  log_info "PostgreSQL 16 installed"
else
  log_info "PostgreSQL $(psql --version 2>/dev/null)"
fi

if command -v redis-cli &>/dev/null; then
  if redis-cli -u "${REDIS_URL}" ping 2>/dev/null | grep -q PONG; then
    log_info "Redis connected"
  else
    log_warn "Redis ping failed — BullMQ queues will NOT work!"
  fi
else
  log_warn "Redis NOT found — Install Redis for production!"
fi

if ! command -v pm2 &>/dev/null; then
  log_step "Installing PM2..."
  npm install -g pm2
  log_info "PM2 installed"
else
  log_info "PM2 $(pm2 -v 2>/dev/null)"
fi

# ─── Step 2: App Directory ──────────────────────────────────────────────────

log_title "Step 2: App Directory"
mkdir -p "${APP_DIR}" "${LOG_DIR}" "${BACKUP_DIR}"
log_info "Ready: ${APP_DIR}"

# ─── Step 3: Backup ────────────────────────────────────────────────────────

log_title "Step 3: Backup"

if sudo -u postgres pg_isready -q 2>/dev/null; then
  DB_EXISTS=$(sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='${DB_NAME}'" 2>/dev/null || echo "0")
  if [ "${DB_EXISTS}" = "1" ]; then
    BACKUP_FILE="${BACKUP_DIR}/aymtrade_${TIMESTAMP}.sql.gz"
    PGPASSWORD="${DB_PASS}" pg_dump -h "${DB_HOST}" -U "${DB_USER}" -d "${DB_NAME}" 2>/dev/null | gzip > "${BACKUP_FILE}" || true
    if [ -f "${BACKUP_FILE}" ] && [ $(stat -c%s "${BACKUP_FILE}" 2>/dev/null || echo 0) -gt 100 ]; then
      log_info "Backup: $(du -h "${BACKUP_FILE}" | cut -f1)"
    fi
    ls -t "${BACKUP_DIR}"/*.sql.gz 2>/dev/null | tail -n +11 | xargs -r rm --
  else
    log_info "No existing database"
  fi
fi

# ─── Step 4: Environment ──────────────────────────────────────────────────

log_title "Step 4: Environment"

ENV_FILE="${APP_DIR}/.env.production"
DOMAIN_VALUE="${DOMAIN:-aymtrade.com}"

if [ ! -f "${ENV_FILE}" ] || [ "${FRESH_INSTALL}" = true ]; then
  AUTH_SECRET_VALUE="${AUTH_SECRET:-$(openssl rand -base64 32 | tr -d '=/+')}"
  ENCRYPTION_KEY_VALUE="${ENCRYPTION_KEY:-$(openssl rand -base64 32 | tr -d '=/+')}"

  cat > "${ENV_FILE}" << EOF
# AYM Trade SaaS — Production (updated: ${TIMESTAMP})

DATABASE_URL=postgresql://${DB_USER}:${DB_PASS}@${DB_HOST}:${DB_PORT}/${DB_NAME}
DIRECT_URL=postgresql://${DB_USER}:${DB_PASS}@${DB_HOST}:${DB_PORT}/${DB_NAME}

AUTH_SECRET=${AUTH_SECRET_VALUE}
ENCRYPTION_KEY=${ENCRYPTION_KEY_VALUE}

ROOT_DOMAIN=${DOMAIN_VALUE}
NEXT_PUBLIC_ROOT_DOMAIN=${DOMAIN_VALUE}
NEXT_PUBLIC_APP_NAME=AYM Trade
NEXT_PUBLIC_APP_URL=https://${DOMAIN_VALUE}

REDIS_URL=${REDIS_URL}

# Telegram (optional — for notifications)
# TELEGRAM_BOT_TOKEN=
EOF

  chmod 600 "${ENV_FILE}"
  log_info "Created .env.production"
else
  log_info ".env.production exists (preserved)"
fi

cp "${ENV_FILE}" "${APP_DIR}/.env"
chmod 600 "${APP_DIR}/.env"

# ─── Step 5: Dependencies ─────────────────────────────────────────────────

log_title "Step 5: Dependencies"
cd "${APP_DIR}"

if [ "${SKIP_BUILD}" = false ]; then
  NPM_LOG="${LOG_DIR}/npm_install_${TIMESTAMP}.log"
  log_step "npm install..."
  npm install --unsafe-perm --legacy-peer-deps 2>&1 | tee "${NPM_LOG}" || {
    log_error "npm install failed! Check: ${NPM_LOG}"
    exit 1
  }
  log_info "Dependencies installed"
else
  log_info "Skipped (--skip-build)"
fi

# ─── Step 6: Database ─────────────────────────────────────────────────────

log_title "Step 6: Database"
cd "${APP_DIR}"

log_step "Generating Prisma client..."
npx prisma generate 2>&1 || { log_error "Prisma generate failed!"; exit 1; }
log_info "Prisma client generated"

_ESC_PASS=$(sql_escape "${DB_PASS}")
sudo -u postgres psql -c "SELECT 1 FROM pg_roles WHERE rolname='${DB_USER}'" | grep -q 1 2>/dev/null || {
  sudo -u postgres psql -c "CREATE USER ${DB_USER} WITH PASSWORD '${_ESC_PASS}';" 2>/dev/null
}
sudo -u postgres psql -c "ALTER USER ${DB_USER} WITH PASSWORD '${_ESC_PASS}';" 2>/dev/null
unset _ESC_PASS

sudo -u postgres psql -c "SELECT 1 FROM pg_database WHERE datname='${DB_NAME}'" | grep -q 1 2>/dev/null || {
  sudo -u postgres psql -c "CREATE DATABASE ${DB_NAME} OWNER ${DB_USER};" 2>/dev/null
  sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE ${DB_NAME} TO ${DB_USER};" 2>/dev/null
  sudo -u postgres psql -d "${DB_NAME}" -c "GRANT ALL ON SCHEMA public TO ${DB_USER};" 2>/dev/null
}
log_info "Database ready: ${DB_NAME}"

export DATABASE_URL="postgresql://${DB_USER}:${DB_PASS}@${DB_HOST}:${DB_PORT}/${DB_NAME}"
export DIRECT_URL="${DATABASE_URL}"

if [ "${FRESH_INSTALL}" = true ]; then
  log_step "Fresh install — dropping and recreating..."
  _ESC_PASS=$(sql_escape "${DB_PASS}")
  sudo -u postgres psql -c "DROP DATABASE IF EXISTS ${DB_NAME};" 2>/dev/null
  sudo -u postgres psql -c "DROP USER IF EXISTS ${DB_USER};" 2>/dev/null
  sudo -u postgres psql -c "CREATE USER ${DB_USER} WITH PASSWORD '${_ESC_PASS}';" 2>/dev/null
  unset _ESC_PASS
  sudo -u postgres psql -c "CREATE DATABASE ${DB_NAME} OWNER ${DB_USER};" 2>/dev/null
  sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE ${DB_NAME} TO ${DB_USER};" 2>/dev/null
  sudo -u postgres psql -d "${DB_NAME}" -c "GRANT ALL ON SCHEMA public TO ${DB_USER};" 2>/dev/null

  if ! PGPASSWORD="${DB_PASS}" psql -h "${DB_HOST}" -U "${DB_USER}" -d "${DB_NAME}" -c 'SELECT 1;' >/dev/null 2>&1; then
    log_error "DB credentials verification failed!"
    exit 1
  fi
  log_info "DB credentials verified"

  npx prisma db push --accept-data-loss 2>&1 || { log_error "Schema push failed!"; exit 1; }
  log_info "Schema pushed"

  log_step "Seeding database (plans + superadmin)..."
  npx prisma db seed 2>&1 || log_warn "seed.ts failed (non-critical)"
  npx tsx prisma/seed-plans.ts 2>&1 || log_warn "seed-plans.ts failed"

  # Create super admin
  log_step "Creating Super Admin (COD AYM)..."
  SA_HASH=""
  _TMP=$(mktemp /tmp/hash.XXXXXX.js)
  echo "const b=require('bcryptjs');console.log(b.hashSync('AYMTrade@2024',10));" > "${_TMP}"
  SA_HASH=$(node "${_TMP}" 2>/dev/null) || true
  rm -f "${_TMP}"
  if [ -n "${SA_HASH}" ]; then
    sudo -u postgres psql -d "${DB_NAME}" -c "
      INSERT INTO \"User\" (\"id\",\"name\",\"phone\",\"passwordHash\",\"role\",\"isActive\",\"createdAt\")
      VALUES (gen_random_uuid(),'Super Admin COD AYM','01000000000','${SA_HASH}','SUPERADMIN',true,NOW())
      ON CONFLICT DO NOTHING;
    " 2>/dev/null && log_info "Super Admin created — Phone: 01000000000 / Pass: AYMTrade@2024"
    log_warn ">>> CHANGE SUPER ADMIN PASSWORD IMMEDIATELY! <<<"
  fi
else
  log_step "Running schema sync..."
  npx prisma db push 2>&1 || { log_error "Schema sync failed!"; exit 1; }
  log_info "Schema synced"
fi

unset DATABASE_URL DIRECT_URL

# ─── Step 7: Build ─────────────────────────────────────────────────────────

if [ "${SKIP_BUILD}" = false ]; then
  log_title "Step 7: Build"
  BUILD_LOG="${LOG_DIR}/build_${TIMESTAMP}.log"

  rm -rf "${APP_DIR}/.next/cache" 2>/dev/null || true

  NEXT_CONFIG="${APP_DIR}/next.config.ts"
  if [ -f "${NEXT_CONFIG}" ] && ! grep -q "standalone" "${NEXT_CONFIG}" 2>/dev/null; then
    sed -i 's/const nextConfig = {/const nextConfig = {\n  output: '\''standalone'\'',/' "${NEXT_CONFIG}" 2>/dev/null || true
    log_info "Standalone output configured"
  fi

  log_step "Building... (heap: ${BUILD_MEMORY}MB)"
  npm run build 2>&1 | tee "${BUILD_LOG}" || {
    log_error "Build failed! See: ${BUILD_LOG}"
    tail -50 "${BUILD_LOG}" 2>/dev/null || true
    exit 1
  }
  log_info "Build completed"

  USE_STANDALONE=true
  [ ! -f "${APP_DIR}/.next/standalone/server.js" ] && USE_STANDALONE=false
  [ ! -d "${APP_DIR}/.next/standalone/.next/static" ] && USE_STANDALONE=false
  [ ! -d "${APP_DIR}/.next/standalone/public" ] && USE_STANDALONE=false

  if [ "${USE_STANDALONE}" = true ]; then
    log_info "Standalone build verified"
  else
    log_warn "Standalone incomplete — falling back to next start"
    USE_STANDALONE=false
  fi
else
  log_info "Build skipped (--skip-build)"
  USE_STANDALONE=true
  [ ! -f "${APP_DIR}/.next/standalone/server.js" ] && USE_STANDALONE=false
fi

# ─── Step 8: PM2 ───────────────────────────────────────────────────────────

log_title "Step 8: PM2"

if [ "${USE_STANDALONE:-false}" = true ]; then
  PM2_SCRIPT='.next/standalone/server.js'
  PM2_ARGS_LINE=""
else
  PM2_SCRIPT='node_modules/.bin/next'
  PM2_ARGS_LINE="args: 'start',"
fi

cat > "${APP_DIR}/ecosystem.config.js" << PM2EOF
module.exports = {
  apps: [
    {
      name: '${PM2_APP_NAME}',
      cwd: '${APP_DIR}',
      script: '${PM2_SCRIPT}',
      ${PM2_ARGS_LINE}
      instances: 1,
      exec_mode: 'fork',
      env: {
        NODE_ENV: 'production',
        PORT: ${APP_PORT},
        HOSTNAME: '0.0.0.0',
      },
      env_file: '${APP_DIR}/.env',
      node_args: '--max-old-space-size=4096',
      max_memory_restart: '4G',
      listen_timeout: 10000,
      kill_timeout: 5000,
      error_file: '${LOG_DIR}/error.log',
      out_file: '${LOG_DIR}/out.log',
      log_date_format: 'YYYY-MM-DD HH:mm:ss',
      merge_logs: true,
      autorestart: true,
      max_restarts: 10,
      restart_delay: 5000,
    },
    {
      name: '${PM2_WORKER_NAME}',
      cwd: '${APP_DIR}',
      script: 'src/lib/workers/worker.ts',
      interpreter: 'node',
      interpreter_args: '--loader tsx',
      instances: 1,
      exec_mode: 'fork',
      env: { NODE_ENV: 'production' },
      env_file: '${APP_DIR}/.env',
      error_file: '${LOG_DIR}/worker-error.log',
      out_file: '${LOG_DIR}/worker-out.log',
      merge_logs: true,
      autorestart: true,
      max_restarts: 10,
      restart_delay: 5000,
    }
  ]
};
PM2EOF

chmod 600 "${APP_DIR}/ecosystem.config.js"

log_step "Starting PM2 processes..."
pm2 delete "${PM2_APP_NAME}" 2>/dev/null || true
pm2 delete "${PM2_WORKER_NAME}" 2>/dev/null || true
pm2 start "${APP_DIR}/ecosystem.config.js"
sleep 5

# Health check
for i in $(seq 1 10); do
  HEALTH=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost:${APP_PORT}/api/health" 2>/dev/null || echo "000")
  if [ "${HEALTH}" = "200" ]; then
    log_info "Health check passed"
    break
  fi
  [ "${i}" = "10" ] && log_warn "Health check failed — check: pm2 logs ${PM2_APP_NAME}"
  sleep 3
done

pm2 save
pm2 startup systemd -u root --hp /root 2>/dev/null || true
log_info "PM2 processes started"

# ─── Step 9: Permissions ──────────────────────────────────────────────────

chmod 600 "${APP_DIR}/.env" "${APP_DIR}/.env.production" "${APP_DIR}/ecosystem.config.js" 2>/dev/null || true

# ─── Step 10: Reverse Proxy ───────────────────────────────────────────────

OLS_BIN="/usr/local/lsws/bin/lswsctrl"
if [ -x "${OLS_BIN}" ]; then
  ${OLS_BIN} graceful 2>/dev/null || ${OLS_BIN} restart 2>/dev/null || true
  log_info "OpenLiteSpeed restarted"
else
  log_warn "OpenLiteSpeed not found — configure reverse proxy manually"
fi

# ─── Done ──────────────────────────────────────────────────────────────────

echo ""
echo "======================================================="
echo "  AYM Trade SaaS — Deployed Successfully"
echo "======================================================="
echo ""
echo "  App Port:     http://localhost:${APP_PORT}"
echo "  Database:     ${DB_NAME} (multi-tenant, shared)"
echo "  Redis:        authenticated"
echo ""
echo "  Super Admin:  Phone: 01000000000"
echo "  Password:     AYMTrade@2024  ← CHANGE IMMEDIATELY!"
echo ""
echo "  Health:       curl http://localhost:${APP_PORT}/api/health"
echo "  PM2 App:      pm2 logs ${PM2_APP_NAME}"
echo "  PM2 Worker:   pm2 logs ${PM2_WORKER_NAME}"
echo "  Logs:         ${LOG_DIR}/"
echo ""
echo "  ┌──────────────────────────────────────────────────────────────┐"
echo "  │  CyberPanel Setup (Wildcard Subdomain):                    │"
echo "  │                                                            │"
echo "  │  1. Add website: aymtrade.com                              │"
echo "  │  2. Add wildcard: *.aymtrade.com → proxy :${APP_PORT}        │"
echo "  │  3. Wildcard SSL (Let's Encrypt): *.aymtrade.com           │"
echo "  │  4. Enable WebSocket Support: ON                           │"
echo "  │  5. Each new company: DNS CNAME *.aymtrade.com → server    │"
echo "  └──────────────────────────────────────────────────────────────┘"
echo ""

echo "${TIMESTAMP} aymtrade deploy fresh=${FRESH_INSTALL} port=${APP_PORT} db=${DB_NAME} standalone=${USE_STANDALONE:-false}" >> "${LOG_DIR}/deployments.log"
