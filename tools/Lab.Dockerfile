# Only tools/build_lab.py assembles this context. It never includes guest images.
FROM python:3.13-slim-trixie AS build
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential ninja-build pkg-config libglib2.0-dev libpixman-1-dev zlib1g-dev xz-utils \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /build
COPY qemu-11.1.2.tar.xz .
RUN echo "731b5681e4bb18be313231579b8efd0296c5b015fa36dc533874b639ba838016  qemu-11.1.2.tar.xz" | sha256sum -c - \
    && mkdir src && tar -xJf qemu-11.1.2.tar.xz --strip-components=1 -C src
RUN apt-get update && apt-get install -y --no-install-recommends libfdt-dev
COPY cic/ cic/
RUN CIC_QEMU=/build/src CIC_BUILD=/build/out CIC_PATCH_ONLY=1 bash cic/build.sh \
    && mkdir out && cd out && ../src/configure --target-list=sh4-softmmu \
       --without-default-features --enable-tcg --disable-docs --disable-werror \
       --disable-tools --disable-guest-agent --disable-rust --disable-install-blobs \
    && ninja -j4 qemu-system-sh4 && strip qemu-system-sh4 \
    && ./qemu-system-sh4 -machine help | grep '^cic '

FROM python:3.13-slim-trixie
RUN apt-get update && apt-get install -y --no-install-recommends libglib2.0-0t64 libpixman-1-0 libfdt1 zlib1g \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /opt/cic
COPY --from=build /build/out/qemu-system-sh4 .
COPY --from=build /build/src/COPYING QEMU-COPYING
COPY IDEmu/ IDEmu/
COPY tools/ tools/
RUN chmod -R a+rX /opt/cic && ./qemu-system-sh4 -machine help | grep '^cic ' \
    && python -IB -c "import sys; sys.path.insert(0, 'IDEmu'); from idemu import cic, most, gps, antaris"
USER 1000:1000
WORKDIR /work
ENTRYPOINT ["python", "-IB", "/opt/cic/tools/cic_guest.py"]
