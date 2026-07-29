#!/usr/bin/env bash
# Extra fixtures for bonus verification (32-bit ELFs, nested targets, root tree).
set -euo pipefail

marker='.famine-coursework-fixture'
for dir in /tmp/test /tmp/test2; do
	[ -f "$dir/$marker" ] || {
		echo "run tests/prepare.sh first" >&2
		exit 1
	}
done

tmpdir=$(mktemp -d)
trap 'rm -rf -- "$tmpdir"' EXIT

cat > "$tmpdir/sample.c" <<'EOF'
#include <stdio.h>
int main(void)
{
	puts(FIXTURE_TEXT);
	return (FIXTURE_STATUS);
}
EOF

gcc -m32 -O2 -fPIE -pie -DFIXTURE_TEXT='"i386-pie-ok"' -DFIXTURE_STATUS=0 \
	-o /tmp/test2/i386-pie "$tmpdir/sample.c"
gcc -m32 -O2 -fno-pie -no-pie -DFIXTURE_TEXT='"i386-exec-ok"' \
	-DFIXTURE_STATUS=11 -o /tmp/test/subdir/i386-exec "$tmpdir/sample.c"

mkdir -p /tmp/test/subdir/deep
gcc -m64 -O2 -fno-pie -no-pie -DFIXTURE_TEXT='"nested-exec-ok"' \
	-DFIXTURE_STATUS=3 -o /tmp/test/subdir/deep/nested-exec "$tmpdir/sample.c"

bonus_root=/tmp/famine-bonus-root
rm -rf -- "$bonus_root"
mkdir -p "$bonus_root/bin" "$bonus_root/etc"
printf '%s\n' "$marker" > "$bonus_root/$marker"
gcc -m64 -O2 -fno-pie -no-pie -DFIXTURE_TEXT='"root-exec-ok"' \
	-DFIXTURE_STATUS=5 -o "$bonus_root/bin/root-exec" "$tmpdir/sample.c"
printf 'bonus root fixture\n' > "$bonus_root/etc/readme.txt"

file /tmp/test2/i386-pie | grep -q 'ELF 32-bit'
file /tmp/test/subdir/i386-exec | grep -q 'ELF 32-bit'
file /tmp/test/subdir/deep/nested-exec | grep -q 'ELF 64-bit'
