# Build host for toolchains that run on any distro with glibc 2.36 or later.
FROM docker.io/library/debian:12-slim

# No python3-dev: gdb would link to this distro's exact libpython version,
# which other distros don't have.
RUN apt-get update && apt-get install -y --no-install-recommends \
        bison bzip2 ca-certificates ccache file flex g++ gcc libc6-dev \
        libexpat1-dev liblzma-dev libncurses-dev libzstd-dev m4 make patch \
        perl pkg-config python3 texinfo wget xz-utils \
    && rm -rf /var/lib/apt/lists/*
