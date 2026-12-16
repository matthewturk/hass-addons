#!/usr/bin/env bash
set -euo pipefail

image="${1:?Pass the locally built RomM add-on image}"

docker run --rm -i --network none --entrypoint /bin/bash "$image" <<'CONTAINER'
set -euo pipefail

mkdir -p /data /run/s6/container_environment /tmp/romm-test
cat > /usr/lib/bashio/bashio.sh <<'BASHIO'
bashio::config() {
    jq -r --arg key "$1" 'if .[$key] == null then "null" else .[$key] end' /data/options.json
}
bashio::config.true() { [ "$(bashio::config "$1")" = true ]; }
bashio::addon.config() { cat /tmp/romm-test/supervisor-options.json; }
bashio::services.available() { return 1; }
bashio::log.info() { :; }
bashio::log.warning() { :; }
bashio::log.error() { printf '%s\n' "$*" >&2; }
bashio::exit.nok() { printf '%s\n' "$*" >&2; exit 1; }
BASHIO

base='{
  "db_host":"localhost", "db_user":"test", "db_passwd":"test",
  "auth_secret_key":"test-key",
  "library_path":"/tmp/romm-test/library",
  "assets_path":"/tmp/romm-test/assets",
  "resources_path":"/tmp/romm-test/resources",
  "config_path":"/tmp/romm-test/config.yml"
}'

assert_environment() {
    local name="$1" expected="$2"
    [ -f "/run/s6/container_environment/$name" ]
    [ "$(cat "/run/s6/container_environment/$name")" = "$expected" ]
}

check_valid() {
    local options="$1" expected="$2"
    printf '%s' "$options" > /data/options.json
    rm -f /run/s6/container_environment/OIDC_AUTH_PARAMS
    /etc/cont-init.d/romm-hass.sh
    local actual=""
    if [ -f /run/s6/container_environment/OIDC_AUTH_PARAMS ]; then
        actual=$(cat /run/s6/container_environment/OIDC_AUTH_PARAMS)
    fi
    [ "$actual" = "$expected" ]
    (cd /backend && OIDC_AUTH_PARAMS="$actual" ROMM_AUTH_SECRET_KEY=test-key \
        /src/.venv/bin/python -c 'from config import OIDC_AUTH_PARAMS')
}

check_valid "$base" ""
check_valid "$(jq '.oidc_auth_params = null' <<< "$base")" ""
check_valid "$(jq '.oidc_auth_params = ""' <<< "$base")" ""
check_valid "$(jq '.oidc_auth_params = "{\"prompt\":\"login\"}"' <<< "$base")" '{"prompt":"login"}'

# An upgraded installation can omit options introduced since it was installed.
printf '%s' "$base" > /data/options.json
rm -f /run/s6/container_environment/FORWARDED_ALLOW_IPS
/etc/cont-init.d/romm-hass.sh
[ ! -f /run/s6/container_environment/FORWARDED_ALLOW_IPS ]
assert_environment WEB_SERVER_CONCURRENCY 2
assert_environment WEB_SERVER_PRELOAD true
assert_environment DEVICE_INSTALL_ENABLED true
assert_environment DB_PORT 3306
[ ! -f /run/s6/container_environment/SMTP_HOST ]
if grep -lx 'null' /run/s6/container_environment/*; then
    echo "Missing options must not be exported as null" >&2
    exit 1
fi

jq '.forwarded_allow_ips = "192.168.10.0/24" | .web_server_preload = false |
    .max_saves_per_slot = 0 | .db_passwd = "null"' <<< "$base" > /data/options.json
/etc/cont-init.d/romm-hass.sh
assert_environment FORWARDED_ALLOW_IPS '192.168.10.0/24'
assert_environment WEB_SERVER_PRELOAD false
assert_environment MAX_SAVES_PER_SLOT 0
assert_environment DB_PASSWD null
/src/.venv/bin/python -c 'from gunicorn.config import Config; c = Config(); c.set("forwarded_allow_ips", "192.168.10.0/24")'

mv /data/options.json /tmp/romm-test/supervisor-options.json
/etc/cont-init.d/romm-hass.sh
assert_environment FORWARDED_ALLOW_IPS '192.168.10.0/24'
assert_environment DB_PASSWD null

printf '%s' '[]' > /data/options.json
if /etc/cont-init.d/romm-hass.sh > /tmp/romm-test/output 2>&1; then
    echo "Expected invalid options to fail" >&2
    exit 1
fi
grep -q 'Unable to load RomM add-on configuration' /tmp/romm-test/output

for value in 'null' '[]' '{bad' '{} {}'; do
    jq --arg value "$value" '.oidc_auth_params = $value' <<< "$base" > /data/options.json
    if /etc/cont-init.d/romm-hass.sh > /tmp/romm-test/output 2>&1; then
        echo "Expected invalid OIDC parameters to fail" >&2
        exit 1
    fi
    grep -q 'oidc_auth_params must be a JSON object or empty' /tmp/romm-test/output
done

echo "RomM configuration checks passed"
CONTAINER
