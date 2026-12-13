# https://developers.home-assistant.io/docs/add-ons/configuration#add-on-dockerfile
ARG BUILD_FROM
FROM $BUILD_FROM

# Install Python 3 and pip
RUN apk add --no-cache python3 py3-pip

# Install Datasette and its dependencies
ARG DATASETTE_VERSION="0.65.2"
RUN pip3 install --no-cache-dir --break-system-packages \
    "datasette==${DATASETTE_VERSION}"

LABEL org.opencontainers.image.title="Home Assistant Add-on: Datasette" \
      org.opencontainers.image.description="An explore-and-publish tool for SQLite data, with support for plugins and multiple databases served from a shared directory." \
      org.opencontainers.image.source="https://github.com/matthewturk/hass-addons" \
      org.opencontainers.image.licenses="BSD-3-Clause"

# Copy root filesystem
COPY rootfs /
