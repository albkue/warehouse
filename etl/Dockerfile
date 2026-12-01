FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    luajit \
    libluajit-5.1-dev \
    luarocks \
    lua5.1 \
    liblua5.1-0-dev \
    lua-socket \
    lua-sec \
    lua-cjson \
    librdkafka-dev \
    libssl-dev \
    m4 \
    build-essential \
    git \
    curl \
    gzip \
    ca-certificates \
    postgresql-client \
    && rm -rf /var/lib/apt/lists/*

RUN luarocks --lua-version=5.1 install moonscript \
    && luarocks --lua-version=5.1 install luaossl OPENSSL_DIR=/usr \
    && luarocks --lua-version=5.1 install pgmoon \
    && luarocks --lua-version=5.1 install busted

# Ensure CLI wrappers (shell scripts) exec LuaJIT so FFI (librdkafka) is always available
RUN for bin in /usr/local/bin/moon /usr/local/bin/moonc /usr/local/bin/busted; do \
      if [ -f "$bin" ]; then sed -i "s|/usr/bin/lua5.1|/usr/bin/luajit|g" "$bin"; fi; \
    done

ENV LUA_PATH="/app/etl/src/?.lua;/app/etl/src/?/init.lua;/usr/local/share/lua/5.1/?.lua;/usr/local/share/lua/5.1/?/init.lua;/usr/share/lua/5.1/?.lua;/usr/share/lua/5.1/?/init.lua;;"
ENV LUA_CPATH="/usr/local/lib/lua/5.1/?.so;/usr/lib/x86_64-linux-gnu/lua/5.1/?.so;/usr/lib/aarch64-linux-gnu/lua/5.1/?.so;;"

WORKDIR /app/etl
