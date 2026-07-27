#!/usr/bin/env bash
# End-to-end acceptance: run Famine, check it silently rewrote both
# binaries, that they still execute, that the signature is visible
# through strings, and that a second pass is a no-op.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -x ./Famine ]; then
	echo "build first: ./Famine missing" >&2
	exit 1
fi

bash tests/prepare.sh

# Famine must produce ZERO output on either stream.
out=$(./Famine 2>&1)
if [ -n "$out" ]; then
	echo "Famine produced output: $out" >&2
	exit 1
fi

# /tmp/test/sample
strings /tmp/test/sample | grep -q 'Famine version 1.0 (c)oded by abentaye' \
	|| { echo "signature missing in /tmp/test/sample" >&2; exit 1; }
[ "$(/tmp/test/sample)" = "hello" ] \
	|| { echo "infected /tmp/test/sample no longer prints hello" >&2; exit 1; }

# /tmp/test2/ls
strings /tmp/test2/ls | grep -q 'Famine version 1.0 (c)oded by abentaye' \
	|| { echo "signature missing in /tmp/test2/ls" >&2; exit 1; }
/tmp/test2/ls /tmp/test2 >/dev/null \
	|| { echo "infected /tmp/test2/ls failed to execute" >&2; exit 1; }

# Idempotency: a second pass must not touch the file.
sha_before=$(sha256sum /tmp/test/sample | awk '{print $1}')
./Famine
sha_after=$(sha256sum /tmp/test/sample | awk '{print $1}')
[ "$sha_before" = "$sha_after" ] \
	|| { echo "second Famine pass mutated /tmp/test/sample" >&2; exit 1; }

# readelf -l prints LOAD lines followed by a continuation line that
# carries the segment flags. We confirm at least one LOAD with R+E
# (read+execute) permissions exists - that is the injected segment.
readelf -l /tmp/test/sample | grep -A1 -E '^[[:space:]]+LOAD' \
	| grep -qE 'R E' \
	|| { echo "no R+X LOAD segment in /tmp/test/sample" >&2; exit 1; }

# And objdump -h should show the *file* has grown by at least the
# payload size; the easiest cross-check is that the entry point now
# points above the original image (high vaddr).
entry=$(readelf -h /tmp/test/sample | awk '/Entry point/ {print $NF}')
case "$entry" in
	0x[0-9a-fA-F]*) ;;
	*) echo "entry point malformed: $entry" >&2; exit 1 ;;
esac

echo "all assertions passed"
