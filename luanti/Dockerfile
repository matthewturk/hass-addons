# https://developers.home-assistant.io/docs/add-ons/configuration#add-on-dockerfile
ARG BUILD_FROM
FROM $BUILD_FROM as builder

# Install build dependencies for Minetest/Luanti Server + PostgreSQL support
RUN apk add --no-cache \
    git cmake samurai gcc g++ \
    postgresql-dev \
    sqlite-dev \
    curl-dev \
    hiredis-dev \
    zstd-dev \
    gmp-dev \
    luajit-dev \
    zlib-dev \
    jsoncpp-dev

# Clone and build Luanti server (5.9.1 base, or you can use the edge luanti)
# We use minetest 5.9.1 to ensure stability with current clients
RUN git clonIe --depth 1 https://github.com/minetest/minetest.git -b 5.9.1 /build && \
    cd /build && \
    cmake -B build -G Ninja \
    -DBUILD_CLIENT=0 \
    -DBUILD_SERVER=1 \
    -DENABLE_POSTGRESQL=1 \
    -DCMAKE_BUILD_TYPE=Release \
    -DRUN_IN_PLACE=0 && \
    ninja -C build -j$(nproc)

# --- Final Stage ---
FROM $BUILD_FROM

# Install runtime dependencies for the server
RUN apk add --no-cache \
    git curl postgresql postgresql-client \
    libpq sqlite-libs libcurl hiredis \
    zstd-libs gmp luajit zlib jsoncpp \
    libstdc++ libgcc

# Copy compiled minetestserver binary from builder 
COPY --from=builder /build/bin/minetestserver /usr/bin/minetestserver

# Create wrapper to match binary names expected by our scripts
RUN ln -s /usr/bin/minetestserver /usr/bin/luanti-server && \
    ln -s /usr/bin/minetestserver /usr/bin/luantiserver

# Download Minetest Game (classic default)
RUN mkdir -p /usr/share/luanti/games /usr/share/minetest/games && \
    git clone --depth 1 https://github.com/minetest/minetest_game.git /usr/share/minetest/games/minetest_game && \
    rm -rf /usr/share/minetest/games/minetest_game/.git && \
    ln -s /usr/share/minetest/games/minetest_game /usr/share/luanti/games/minetest_game

# Copy builtin from builder
COPY --from=builder /build/builtin /usr/share/minetest/builtin

# Copy root filesystem
COPY rootfs /
