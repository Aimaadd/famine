#!/usr/bin/env bash
# Populate /tmp/test and /tmp/test2 with sample 64-bit ELF binaries
# that Famine can chew on. Idempotent: re-running just re-creates the
# binaries from scratch.
set -euo pipefail

rm -rf /tmp/test /tmp/test2
mkdir -p /tmp/test /tmp/test2

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

cat > "$tmpdir/sample.c" <<'EOF'
#include <stdio.h>
int main(void)
{
	printf("hello");
	return 0;
}
EOF

# Default Ubuntu gcc emits PIE (ET_DYN); the subject requires we cope
# with both ET_EXEC and ET_DYN, so we keep the default settings.
gcc -m64 -O2 -o /tmp/test/sample "$tmpdir/sample.c"

cp /bin/ls /tmp/test2/ls
chmod +x /tmp/test2/ls

# Sanity: confirm both targets are 64-bit ELF before handing off.
file /tmp/test/sample | grep -q 'ELF 64-bit'
file /tmp/test2/ls   | grep -q 'ELF 64-bit'
