#!/bin/bash

source /usr/lib/bashio/bashio.sh

if [ -f /data/options.json ]; then
    if ! addon_options=$(cat /data/options.json); then
        bashio::exit.nok "Unable to read RomM add-on configuration"
    fi
else
    if ! addon_options=$(bashio::addon.config); then
        bashio::exit.nok "Unable to read RomM add-on configuration from Supervisor"
    fi
fi

if ! addon_options=$(printf '%s' "$addon_options" | jq -ce \
    --slurpfile defaults /etc/romm-addon-defaults.json \
    'if type != "object" or ($defaults | length != 1 or (.[0] | type != "object"))
     then error("add-on options and defaults must be JSON objects")
     else $defaults[0] + with_entries(select(.value != null)) end'); then
    bashio::exit.nok "Unable to load RomM add-on configuration"
fi

option_value() {
    jq -r --arg key "$1" 'if .[$key] == null then "" else .[$key] end' <<< "$addon_options"
}

option_true() {
    [ "$(option_value "$1")" = "true" ]
}

persist_s6_environment() {
    local name
    local environment_dir="/run/s6/container_environment"

    if [ ! -d "$environment_dir" ]; then
        bashio::log.error "s6 container environment directory is missing"
        bashio::exit.nok "Cannot pass RomM configuration to supervised services"
    fi

    for name in "$@"; do
        if [[ -v "$name" ]]; then
            if ! printf '%s' "${!name}" > "${environment_dir}/${name}" \
                || ! chmod 600 "${environment_dir}/${name}"; then
                bashio::log.error "Failed to persist environment variable ${name}"
                bashio::exit.nok "Cannot pass RomM configuration to supervised services"
            fi
        fi
    done
}

# ==============================================================================
# Configure RomM before its services start
# s6-overlay docs: https://github.com/just-containers/s6-overlay
#
# RomM 5.x manages valkey, gunicorn, nginx, RQ scheduler/worker, and
# the filesystem watcher internally via its /init script. This script only
# handles Home Assistant add-on integration: reading config, setting
# environment variables, and setting up paths/symlinks.
# ==============================================================================

bashio::log.info "Starting RomM..."

# Declare variables
declare db_host
declare db_name
declare db_user
declare db_passwd
declare auth_secret_key
declare library_path
declare assets_path
declare resources_path
declare config_path

# Get configuration values
db_host=$(option_value 'db_host')
db_name=$(option_value 'db_name')
db_user=$(option_value 'db_user')
db_passwd=$(option_value 'db_passwd')
auth_secret_key=$(option_value 'auth_secret_key')
library_path=$(option_value 'library_path')
assets_path=$(option_value 'assets_path')
resources_path=$(option_value 'resources_path')
config_path=$(option_value 'config_path')

# Check for MariaDB service if not configured manually
if [ -z "$db_host" ] && bashio::services.available 'mariadb'; then
    bashio::log.info "MariaDB service detected. Using MariaDB add-on for database."
    db_host=$(bashio::services 'mariadb' 'host')
    db_user=$(bashio::services 'mariadb' 'username')
    db_passwd=$(bashio::services 'mariadb' 'password')
fi

# Export database environment variables
if [ -n "$db_host" ]; then
    export DB_HOST="${db_host}"
    export DB_PORT="$(option_value 'db_port')"
    export DB_NAME="${db_name:-romm}"
    export DB_USER="${db_user}"
    export DB_PASSWD="${db_passwd}"
    export ROMM_DB_DRIVER="mariadb"
    bashio::log.info "Using database at ${db_host}"
else
    bashio::log.error "No database configured! RomM requires a MariaDB/MySQL or PostgreSQL database."
    bashio::log.error "Please configure the database settings or install the MariaDB add-on."
    bashio::exit.nok "Missing database configuration"
fi

# Set auth secret key (the init script also generates one if empty, but we set
# it here so it persists across restarts when provided via the HA config)
if [ -n "$auth_secret_key" ]; then
    export ROMM_AUTH_SECRET_KEY="${auth_secret_key}"
else
    bashio::log.warning "No 'auth_secret_key' provided in configuration."
    bashio::log.warning "A random key will be generated, but sessions will reset when RomM restarts."
fi

export ROMM_BASE_URL="$(option_value 'romm_base_url')"
export KIOSK_MODE="$(option_value 'kiosk_mode')"
export TZ="$(option_value 'timezone')"
export ROMM_SESSION_SECURE_COOKIE="$(option_value 'romm_session_secure_cookie')"

if ! oidc_auth_params=$(option_value 'oidc_auth_params'); then
    bashio::exit.nok "Unable to read oidc_auth_params"
fi
if [ -n "$oidc_auth_params" ]; then
    if ! jq -e -s 'length == 1 and (.[0] | type == "object")' \
        >/dev/null <<< "$oidc_auth_params"; then
        bashio::exit.nok "oidc_auth_params must be a JSON object or empty"
    fi
    export OIDC_AUTH_PARAMS="${oidc_auth_params}"
fi

# Debug logging configuration
if option_true 'debug_enabled'; then
    bashio::log.info "Enabling debug logging..."
    export LOGLEVEL="DEBUG"
fi

# Export optional API keys
screenscraper_user=$(option_value 'screenscraper_user')
screenscraper_password=$(option_value 'screenscraper_password')
if [ -n "$screenscraper_user" ] && [ -n "$screenscraper_password" ]; then
    export SCREENSCRAPER_USER="${screenscraper_user}"
    export SCREENSCRAPER_PASSWORD="${screenscraper_password}"
    bashio::log.info "ScreenScraper configured"
elif [ -n "$screenscraper_user" ]; then
    bashio::log.warning "ScreenScraper user provided but password is missing"
fi

retroachievements_api_key=$(option_value 'retroachievements_api_key')
if [ -n "$retroachievements_api_key" ]; then
    export RETROACHIEVEMENTS_API_KEY="${retroachievements_api_key}"
    bashio::log.info "RetroAchievements configured"
fi

steamgriddb_api_key=$(option_value 'steamgriddb_api_key')
if [ -n "$steamgriddb_api_key" ]; then
    export STEAMGRIDDB_API_KEY="${steamgriddb_api_key}"
    bashio::log.info "SteamGridDB configured"
fi

hasheous_api_enabled=$(option_value 'hasheous_api_enabled')
export HASHEOUS_API_ENABLED="${hasheous_api_enabled:-true}"

launchbox_api_enabled=$(option_value 'launchbox_api_enabled')
export LAUNCHBOX_API_ENABLED="${launchbox_api_enabled:-false}"

# Additional metadata providers (added in RomM 5.3+)
igdb_client_id=$(option_value 'igdb_client_id')
if [ -n "$igdb_client_id" ]; then export IGDB_CLIENT_ID="${igdb_client_id}"; fi

igdb_client_secret=$(option_value 'igdb_client_secret')
if [ -n "$igdb_client_secret" ]; then export IGDB_CLIENT_SECRET="${igdb_client_secret}"; fi

mobygames_api_key=$(option_value 'mobygames_api_key')
if [ -n "$mobygames_api_key" ]; then export MOBYGAMES_API_KEY="${mobygames_api_key}"; fi

upc_lookup_api_key=$(option_value 'upc_lookup_api_key')
if [ -n "$upc_lookup_api_key" ]; then export UPC_LOOKUP_API_KEY="${upc_lookup_api_key}"; fi

export HLTB_API_ENABLED="$(option_value 'hltb_api_enabled')"
export STEAM_API_ENABLED="$(option_value 'steam_api_enabled')"
demozoo_api_key=$(option_value 'demozoo_api_key')
if [ -n "$demozoo_api_key" ]; then export DEMOZOO_API_KEY="${demozoo_api_key}"; fi
steam_api_key=$(option_value 'steam_api_key')
if [ -n "$steam_api_key" ]; then export STEAM_API_KEY="${steam_api_key}"; fi
export POUET_API_ENABLED="$(option_value 'pouet_api_enabled')"
export CSDB_API_ENABLED="$(option_value 'csdb_api_enabled')"
export PLAYMATCH_API_ENABLED="$(option_value 'playmatch_api_enabled')"
export TGDB_API_ENABLED="$(option_value 'tgdb_api_enabled')"
export FLASHPOINT_API_ENABLED="$(option_value 'flashpoint_api_enabled')"

hasheous_api_url=$(option_value 'hasheous_api_url')
if [ -n "$hasheous_api_url" ]; then export HASHEOUS_API_URL="${hasheous_api_url}"; fi

playmatch_api_url=$(option_value 'playmatch_api_url')
if [ -n "$playmatch_api_url" ]; then export PLAYMATCH_API_URL="${playmatch_api_url}"; fi

# Email / notifications (off until SMTP_HOST and SMTP_FROM are set)
smtp_host=$(option_value 'smtp_host')
smtp_username=$(option_value 'smtp_username')
smtp_password=$(option_value 'smtp_password')
smtp_from=$(option_value 'smtp_from')
export SMTP_PORT="$(option_value 'smtp_port')"
export SMTP_SECURITY="$(option_value 'smtp_security')"
if [ -n "$smtp_host" ]; then
    export SMTP_HOST="${smtp_host}"
    if [ -n "$smtp_username" ]; then export SMTP_USERNAME="${smtp_username}"; fi
    if [ -n "$smtp_password" ]; then export SMTP_PASSWORD="${smtp_password}"; fi
    if [ -n "$smtp_from" ]; then export SMTP_FROM="${smtp_from}"; fi
    bashio::log.info "SMTP configured (from: ${smtp_from:-unset})"
fi

# Performance tuning
export SCAN_WORKERS="$(option_value 'scan_workers')"
export WEB_SERVER_CONCURRENCY="$(option_value 'web_server_concurrency')"
export WEB_SERVER_PRELOAD="$(option_value 'web_server_preload')"
export DB_POOL_RECYCLE_SECONDS="$(option_value 'db_pool_recycle_seconds')"
export SEVEN_ZIP_TIMEOUT="$(option_value 'seven_zip_timeout')"
export MAX_SAVES_PER_SLOT="$(option_value 'max_saves_per_slot')"
export TASK_TIMEOUT="$(option_value 'task_timeout')"
export TASK_RESULT_TTL="$(option_value 'task_result_ttl')"
export ROM_PATCHER_TIMEOUT="$(option_value 'rom_patcher_timeout')"
export ROM_PATCHER_MAX_FILE_SIZE_BYTES="$(option_value 'rom_patcher_max_file_size_bytes')"
export ROM_PATCHER_MAX_CONCURRENCY="$(option_value 'rom_patcher_max_concurrency')"

# Filesystem rescans
export ENABLE_RESCAN_ON_FILESYSTEM_CHANGE="$(option_value 'enable_rescan_on_filesystem_change')"
export RESCAN_ON_FILESYSTEM_CHANGE_DELAY="$(option_value 'rescan_on_filesystem_change_delay')"
export ENABLE_SCHEDULED_RESCAN="$(option_value 'enable_scheduled_rescan')"
export SCHEDULED_RESCAN_CRON="$(option_value 'scheduled_rescan_cron')"

# Library conversion
export ROM_CONVERTO_ENABLED="$(option_value 'rom_converto_enabled')"
export ROM_CONVERTO_TIMEOUT="$(option_value 'rom_converto_timeout')"
export ROM_CONVERTO_MAX_CONCURRENCY="$(option_value 'rom_converto_max_concurrency')"

# Audit log
export AUDIT_LOG_RETENTION_DAYS="$(option_value 'audit_log_retention_days')"

# Save synchronization snapshots
export SNAPSHOT_RETENTION="$(option_value 'snapshot_retention')"
export SNAPSHOT_BRANCH_LIFETIME_DAYS="$(option_value 'snapshot_branch_lifetime_days')"
export ENABLE_SCHEDULED_PRUNE_SNAPSHOTS="$(option_value 'enable_scheduled_prune_snapshots')"
export SCHEDULED_PRUNE_SNAPSHOTS_CRON="$(option_value 'scheduled_prune_snapshots_cron')"

# Browser player toggles
export DISABLE_JSDOS="$(option_value 'disable_jsdos')"
export DISABLE_PICO8="$(option_value 'disable_pico8')"
export DISABLE_EASYRPG="$(option_value 'disable_easyrpg')"

# Device install / push-to-device
export DEVICE_INSTALL_ENABLED="$(option_value 'device_install_enabled')"
export DEVICE_INSTALL_REQUEST_TTL_DAYS="$(option_value 'device_install_request_ttl_days')"
export DEVICE_INSTALL_EXCLUDED_PLATFORM_SLUGS="$(option_value 'device_install_excluded_platform_slugs')"

sync_retroarch_psp_serial_map=$(option_value 'sync_retroarch_psp_serial_map')
if [ -n "$sync_retroarch_psp_serial_map" ]; then export SYNC_RETROARCH_PSP_SERIAL_MAP="${sync_retroarch_psp_serial_map}"; fi

# Reverse proxy / cross-origin
romm_cors_allowed_origins=$(option_value 'romm_cors_allowed_origins')
if [ -n "$romm_cors_allowed_origins" ]; then export ROMM_CORS_ALLOWED_ORIGINS="${romm_cors_allowed_origins}"; fi

forwarded_allow_ips=$(option_value 'forwarded_allow_ips')
if [ -n "$forwarded_allow_ips" ]; then export FORWARDED_ALLOW_IPS="${forwarded_allow_ips}"; fi

# SSL Configuration
# RomM 5.x nginx only listens on HTTP, so when SSL is enabled we inject a TLS
# listener into the nginx template. The official entrypoint renders the template
# via envsubst before nginx starts. A fresh container always starts from the
# pristine image template, so this is applied once per start.
if option_true 'ssl'; then
    CERTFILE=$(option_value 'certfile')
    KEYFILE=$(option_value 'keyfile')
    if [ -f "/ssl/${CERTFILE}" ] && [ -f "/ssl/${KEYFILE}" ]; then
        bashio::log.info "Configuring SSL..."
        ROMM_SSL_PORT="8443"
        export ROMM_SSL_PORT
        NGINX_TEMPLATE="/etc/nginx/templates/default.conf.template"
        if [ -f "$NGINX_TEMPLATE" ] && ! grep -q "listen ${ROMM_SSL_PORT} ssl;" "$NGINX_TEMPLATE"; then
            sed -i "/listen \${ROMM_PORT};/a\\
    listen ${ROMM_SSL_PORT} ssl;\\
    ssl_certificate /ssl/${CERTFILE};\\
    ssl_certificate_key /ssl/${KEYFILE};\\
    ssl_protocols TLSv1.2 TLSv1.3;" "$NGINX_TEMPLATE"
        fi
        bashio::log.info "SSL enabled on port ${ROMM_SSL_PORT} (HTTP stays on port ${ROMM_PORT:-8080})"
    else
        bashio::log.error "SSL certificates available?"
        if [ ! -f "/ssl/${CERTFILE}" ]; then bashio::log.error "Missing: /ssl/${CERTFILE}"; fi
        if [ ! -f "/ssl/${KEYFILE}" ]; then bashio::log.error "Missing: /ssl/${KEYFILE}"; fi
        bashio::exit.nok "Missing SSL certificates"
    fi
fi

# Verify HASS mounts
if [ -d "/share" ]; then
    bashio::log.info "HASS /share mount detected."
else
    bashio::log.warning "HASS /share mount NOT detected. Local folder will be used."
fi

if [ -d "/media" ]; then
    bashio::log.info "HASS /media mount detected."
else
    bashio::log.warning "HASS /media mount NOT detected. Local folder will be used."
fi

if [ -d "/config" ]; then
    bashio::log.info "HASS /config directory detected."
elif [ -d "/homeassistant" ]; then
    bashio::log.info "Linking /homeassistant to /config..."
    ln -s /homeassistant /config
else
    bashio::log.warning "No HASS configuration directory found. Local folder will be used."
fi

# Keep this in sync with the Dockerfile: s6 clears the cont-init environment.
export ROMM_BASE_PATH="/data/romm"
mkdir -p "${ROMM_BASE_PATH}"

bashio::log.info "Library path: ${library_path}"
bashio::log.info "Assets path: ${assets_path}"
bashio::log.info "Resources path: ${resources_path}"

# Create the target directories on the HASS shares
mkdir -p "${library_path}"
mkdir -p "${assets_path}"
mkdir -p "${resources_path}"

# Copy default resources if the directory is empty
if [ -z "$(ls -A "${resources_path}")" ] && [ -d "/romm/resources" ] && [ ! -L "/romm/resources" ]; then
    if [ -n "$(ls -A "/romm/resources" 2>/dev/null)" ]; then
        bashio::log.info "Pre-seeding resources directory with default files..."
        cp -rp /romm/resources/. "${resources_path}/"
    fi
fi

# Symlink them into our writable base path
mkdir -p "${ROMM_BASE_PATH}"
ln -snf "${library_path}" "${ROMM_BASE_PATH}/library"
ln -snf "${assets_path}" "${ROMM_BASE_PATH}/assets"
ln -snf "${resources_path}" "${ROMM_BASE_PATH}/resources"

# Setup persistent config
bashio::log.info "Configuring RomM config file at ${config_path}..."

mkdir -p "$(dirname "${config_path}")"
if [ ! -f "${config_path}" ]; then
    if [ -f "/data/config/config.yml" ]; then
        bashio::log.info "Migrating existing configuration from /data/config/config.yml..."
        cp "/data/config/config.yml" "${config_path}"
    else
        echo "{}" > "${config_path}"
    fi
    chmod 666 "${config_path}"
fi

# Link config to the internal locations RomM expects
mkdir -p "/romm/config" 2>/dev/null || true
ln -sf "${config_path}" "/romm/config/config.yml" 2>/dev/null || true
mkdir -p "${ROMM_BASE_PATH}/config"
ln -sf "${config_path}" "${ROMM_BASE_PATH}/config/config.yml"

bashio::log.info "Internal symlink created: $(ls -l /romm/config/config.yml)"

# Networking configuration
export ROMM_PORT="8080"
export HOST="0.0.0.0"

# Deep-scanning size support
ROMM_HANDLER="/backend/handler/filesystem/roms_handler.py"
if [ -f "$ROMM_HANDLER" ]; then
    if option_true 'enable_deep_scanning'; then
        bashio::log.info "Enabling deep-scanning patch for uncompressed zip size calculation..."

        if ! grep -q "_get_deep_size" "$ROMM_HANDLER"; then
            sed -i "/class FSRomsHandler(FSHandler):/a \\
    def _get_deep_size(self, path):\\
        try:\\
            import zipfile\\
            path_str = str(path).lower()\\
            if path_str.endswith('.zip'):\\
                with zipfile.ZipFile(path) as z: return max(f.file_size for f in z.infolist())\\
            if path_str.endswith(('.tar', '.tar.gz', '.tgz', '.tar.bz2', '.tar.xz')):\\
                import tarfile\\
                with tarfile.open(path) as t: return max(m.size for m in t.getmembers() if m.isfile())\\
            if path_str.endswith('.7z'):\\
                import subprocess\\
                res = subprocess.run(['7zz', 'l', '-slt', '-ba', str(path)], capture_output=True, text=True, check=True)\\
                sizes = [int(l.split('=')[1]) for l in res.stdout.splitlines() if l.startswith('Size = ')]\\
                if sizes: return max(sizes)\\
        except: pass\\
        return os.stat(path).st_size" "$ROMM_HANDLER"

            sed -i "s/os\.stat(abs_file_path)\.st_size/self._get_deep_size(abs_file_path)/" "$ROMM_HANDLER"
        else
            bashio::log.info "Deep-scanning patch already applied."
        fi
    else
        bashio::log.info "Deep-scanning disabled."
        if grep -q "self._get_deep_size(abs_file_path)" "$ROMM_HANDLER"; then
             bashio::log.info "Reverting deep-scanning usage..."
             sed -i "s/self\._get_deep_size(abs_file_path)/os.stat(abs_file_path).st_size/" "$ROMM_HANDLER"
        fi
    fi
fi

bashio::log.info "Configuration complete. Starting RomM services..."

persist_s6_environment \
    DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWD ROMM_DB_DRIVER ROMM_AUTH_SECRET_KEY \
    ROMM_BASE_URL KIOSK_MODE TZ ROMM_SESSION_SECURE_COOKIE OIDC_AUTH_PARAMS LOGLEVEL \
    SCREENSCRAPER_USER SCREENSCRAPER_PASSWORD RETROACHIEVEMENTS_API_KEY STEAMGRIDDB_API_KEY \
    HASHEOUS_API_ENABLED LAUNCHBOX_API_ENABLED IGDB_CLIENT_ID IGDB_CLIENT_SECRET MOBYGAMES_API_KEY \
    UPC_LOOKUP_API_KEY HLTB_API_ENABLED STEAM_API_ENABLED DEMOZOO_API_KEY STEAM_API_KEY \
    POUET_API_ENABLED CSDB_API_ENABLED PLAYMATCH_API_ENABLED TGDB_API_ENABLED FLASHPOINT_API_ENABLED \
    HASHEOUS_API_URL PLAYMATCH_API_URL SMTP_PORT SMTP_SECURITY SMTP_HOST SMTP_USERNAME SMTP_PASSWORD SMTP_FROM \
    SCAN_WORKERS WEB_SERVER_CONCURRENCY WEB_SERVER_PRELOAD DB_POOL_RECYCLE_SECONDS SEVEN_ZIP_TIMEOUT \
    MAX_SAVES_PER_SLOT TASK_TIMEOUT TASK_RESULT_TTL ROM_PATCHER_TIMEOUT ROM_PATCHER_MAX_FILE_SIZE_BYTES \
    ROM_PATCHER_MAX_CONCURRENCY ENABLE_RESCAN_ON_FILESYSTEM_CHANGE RESCAN_ON_FILESYSTEM_CHANGE_DELAY \
    ENABLE_SCHEDULED_RESCAN SCHEDULED_RESCAN_CRON ROM_CONVERTO_ENABLED ROM_CONVERTO_TIMEOUT \
    ROM_CONVERTO_MAX_CONCURRENCY AUDIT_LOG_RETENTION_DAYS SNAPSHOT_RETENTION SNAPSHOT_BRANCH_LIFETIME_DAYS \
    ENABLE_SCHEDULED_PRUNE_SNAPSHOTS SCHEDULED_PRUNE_SNAPSHOTS_CRON DISABLE_JSDOS DISABLE_PICO8 \
    DISABLE_EASYRPG DEVICE_INSTALL_ENABLED DEVICE_INSTALL_REQUEST_TTL_DAYS DEVICE_INSTALL_EXCLUDED_PLATFORM_SLUGS \
    SYNC_RETROARCH_PSP_SERIAL_MAP ROMM_CORS_ALLOWED_ORIGINS FORWARDED_ALLOW_IPS ROMM_SSL_PORT ROMM_BASE_PATH \
    ROMM_PORT HOST
