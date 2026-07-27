#!/usr/bin/env bash
# Wipe the two playground directories. Anything outside /tmp/test*
# is left untouched - Famine itself is sandboxed to those paths.
set -euo pipefail

rm -rf /tmp/test /tmp/test2
mkdir -p /tmp/test /tmp/test2
