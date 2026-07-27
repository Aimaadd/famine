# Famine build/test environment.
#
# The subject requires a 64-bit Linux ELF target (grading was designed
# on Debian 7 64-bit, kernel > 3.14). We use a modern Debian so the
# toolchain is current, and pin the platform to linux/amd64 so the
# produced binary is genuine x86-64 even when built on Apple Silicon.
#
#   docker build --platform=linux/amd64 -t famine .
#   docker run --rm --platform=linux/amd64 famine          # runs tests/run.sh
#   docker run --rm -it --platform=linux/amd64 famine bash # interactive shell
FROM debian:bookworm-slim

# build-essential -> gcc, make, libc6-dev (also pulls binutils:
# readelf, objdump, strings, nm). file(1) is used by the test harness
# to confirm the ELF class; coreutils (sha256sum) ships in the base.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        binutils \
        file \
        bash \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /famine

# Copy sources first, build once at image-build time.
COPY . .
RUN make re

# Default: run the end-to-end acceptance suite. Override with `bash`
# for an interactive session.
CMD ["bash", "tests/run.sh"]
