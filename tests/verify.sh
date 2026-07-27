#!/usr/bin/env bash
# Convenience: run all the off-the-acceptance-checklist verifications
# in one go. Not part of the deliverable, just useful during development.
set -uo pipefail
cd "$(dirname "$0")/.."

echo "=== silent with empty dirs ==="
bash tests/teardown.sh
./Famine; echo "silent_empty_exit=$?"

echo "=== silent with missing dirs ==="
rm -rf /tmp/test /tmp/test2
./Famine 2>&1; echo "missing_exit=$?"

mkdir -p /tmp/test /tmp/test2
bash tests/prepare.sh

echo "=== size before / after ==="
ls -la /tmp/test/sample
cp /tmp/test/sample /tmp/test/sample.orig
./Famine
ls -la /tmp/test/sample /tmp/test/sample.orig
rm -f /tmp/test/sample.orig

echo "=== infected binaries still execute ==="
/tmp/test/sample; echo "sample_exit=$?"
/tmp/test2/ls /tmp/test2 >/dev/null; echo "ls_exit=$?"

echo "=== signature visible ==="
strings /tmp/test/sample | grep Famine
strings /tmp/test2/ls | grep Famine

echo "=== readelf headers ==="
readelf -h /tmp/test/sample | grep -E 'Entry point|Type|Machine'

echo "=== readelf segments ==="
readelf -l /tmp/test/sample | sed -n '/Program Headers:/,/Section to Segment/p'
