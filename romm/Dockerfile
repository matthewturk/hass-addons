# https://developers.home-assistant.io/docs/add-ons/configuration#add-on-dockerfile
# Use romm's official image as base
ARG BUILD_FROM
FROM ${BUILD_FROM}

# Re-declare build args after FROM
ARG BASHIO_VERSION

# Install dependencies for the build/init (not already in base)
RUN apk add --no-cache \
    xz \
    jq \
    && ln -sf /bin/bash /usr/bin/bash

# Silence a benign Python 3.14 SyntaxWarning emitted at import time by the
# mariadb connector's docstring (an invalid `\*` escape sequence). Cosmetic
# only, from the pinned upstream package; fix the source instead of muting
# warnings globally.
RUN for venv in /app/.venv /src/.venv; do \
    if [ -d "$venv" ]; then \
        find "$venv" -type f -path '*/mariadb/connectionpool.py' \
            -exec sed -i 's/\\\*/\\\\*/g' {} +; \
    fi; \
    done

# Install bashio for Home Assistant add-on integration
RUN curl -sSL -o /tmp/bashio.tar.gz \
    "https://github.com/hassio-addons/bashio/archive/v${BASHIO_VERSION}.tar.gz" \
    && mkdir -p /tmp/bashio \
    && tar zxvf /tmp/bashio.tar.gz --strip 1 -C /tmp/bashio \
    && mv /tmp/bashio/lib /usr/lib/bashio \
    && ln -s /usr/lib/bashio/bashio /usr/bin/bashio \
    && chmod a+x /usr/bin/bashio \
    && rm -rf /tmp/*

# Setup persistent config
COPY rootfs /

# Make scripts executable
RUN chmod a+x /etc/services.d/romm/run \
    && chmod a+x /etc/services.d/romm/finish \
    && chmod a+x /etc/cont-init.d/romm-hass.sh

# RomM 5.5 already includes s6-overlay. Run it directly at PID 1; legacy
# cont-init executes the Home Assistant configuration before RomM services.
ENTRYPOINT ["/docker-entrypoint.sh"]
CMD ["/init"]
