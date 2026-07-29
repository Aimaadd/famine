# Famine build/test environment.
#
# The subject requires a 64-bit Linux ELF target (grading was designed
# on Debian 7 64-bit, kernel > 3.14). We use a modern Debian so the
# toolchain is current, and pin the platform to linux/amd64 so the
# produced binary is genuine x86-64 even when built on Apple Silicon.
#
#   docker build --platform=linux/amd64 -t famine .
#   docker run --rm --platform=linux/amd64 famine          # runs tests/run.sh
#   docker run --rm --platform=linux/amd64 famine bash tests/run_bonus.sh
#   docker run --rm -it --platform=linux/amd64 famine bash # interactive shell
FROM debian:bookworm-slim

RUN dpkg --add-architecture i386 \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        gcc-multilib \
        libc6-dev-i386 \
        binutils \
        file \
        bash \
        ca-certificates \
        util-linux \
        wget \
        xz-utils \
    && wget -qO /tmp/upx.tar.xz \
        https://github.com/upx/upx/releases/download/v4.2.4/upx-4.2.4-amd64_linux.tar.xz \
    && tar -xJf /tmp/upx.tar.xz -C /tmp \
    && mv /tmp/upx-4.2.4-amd64_linux/upx /usr/local/bin/upx \
    && rm -rf /tmp/upx.tar.xz /tmp/upx-4.2.4-amd64_linux \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /famine

COPY . .
RUN make re

CMD ["bash", "tests/run.sh"]
