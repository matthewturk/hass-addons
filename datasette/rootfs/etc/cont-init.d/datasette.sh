#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
# ==============================================================================
# Initialize Datasette configuration
# ==============================================================================

bashio::log.info "Configuring Datasette..."

declare database_dir
declare plugins
declare default_page_size
declare allow_download
declare immutable

database_dir=$(bashio::config 'database_dir')
plugins=$(bashio::config 'plugins')
default_page_size=$(bashio::config 'default_page_size')
allow_download=$(bashio::config 'allow_download')
immutable=$(bashio::config 'immutable')

# Validate database directory exists
if [[ ! -d "${database_dir}" ]]; then
    bashio::log.warning \
        "Database directory '${database_dir}' does not exist. Creating it."
    mkdir -p "${database_dir}"
fi

# Install plugins if configured
#
# Plugins are installed into a persistent directory under /data so they
# survive container restarts. A stamp file records the configured plugin
# list; when the list is unchanged we skip pip entirely, avoiding any PyPI
# traffic on every restart. Wheel downloads are additionally cached under
# /data so even the first install after a config change reuses cached files.
python_packages_dir="/data/python-packages"
pip_cache_dir="/data/pip-cache"
plugin_stamp_file="${python_packages_dir}/.plugins-installed"

install_plugins() {
    if [[ -f "${plugin_stamp_file}" ]] && \
        [[ "$(<"${plugin_stamp_file}")" == "${plugins}" ]]; then
        bashio::log.info "Plugins already installed; skipping"
        return 0
    fi

    rm -rf "${python_packages_dir}"
    mkdir -p "${python_packages_dir}" "${pip_cache_dir}"

    bashio::log.info "Installing plugins: ${plugins}"
    # shellcheck disable=SC2086
    if ! PIP_CACHE_DIR="${pip_cache_dir}" \
        pip3 install --break-system-packages --target "${python_packages_dir}" \
        ${plugins}; then
        bashio::log.error "Plugin installation failed"
        exit 1
    fi

    printf '%s' "${plugins}" > "${plugin_stamp_file}"
}

if [[ -n "${plugins}" ]]; then
    install_plugins
fi

bashio::log.info "Datasette configured"
bashio::log.info "  Database directory: ${database_dir}"
bashio::log.info "  Default page size: ${default_page_size}"
bashio::log.info "  Allow download: ${allow_download}"
bashio::log.info "  Immutable mode: ${immutable}"
