#!/usr/bin/env bash
# Build from scratch, run the isolated acceptance suite, then clean artifacts.
set -euo pipefail
cd "$(dirname "$0")/.."

make re
bash tests/run.sh
make fclean
