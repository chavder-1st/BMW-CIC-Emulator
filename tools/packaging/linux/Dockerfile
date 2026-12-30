ARG OS=scratch
FROM ${OS} AS window
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    xvfb xauth xdotool && rm -rf /var/lib/apt/lists/*

FROM window AS builder
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    g++ cmake make pkg-config python3 libsdl2-dev libfreetype-dev libcurl4-openssl-dev libjson-c-dev libpng-dev \
    fonts-dejavu-core squashfs-tools desktop-file-utils ca-certificates curl && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY . .
RUN --network=none cmake -S . -B build/desktop -DCMAKE_BUILD_TYPE=Release && \
    cmake --build build/desktop --parallel 3 && \
    ctest --test-dir build/desktop --output-on-failure
RUN tools/packaging/linux/bundle.sh

FROM scratch AS installer
COPY --from=builder /src/dist/*.AppImage /
