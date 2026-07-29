#!/usr/bin/env bash
# Create disposable fixtures only in the two subject-mandated directories.
set -euo pipefail

marker='.famine-coursework-fixture'
for dir in /tmp/test /tmp/test2; do
	if [ -e "$dir" ] || [ -L "$dir" ]; then
		echo "refusing to replace existing $dir" >&2
		exit 1
	fi
done
for dir in /tmp/test /tmp/test2; do
	mkdir -- "$dir"
	printf '%s\n' "$marker" > "$dir/$marker"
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

# Exercise both normal ELF64 executable forms using binaries compiled solely
# for this test. No host executable is ever copied or modified.
gcc -m64 -O2 -fPIE -pie -DFIXTURE_TEXT='"pie-ok"' -DFIXTURE_STATUS=0 \
	-o /tmp/test/pie "$tmpdir/sample.c"
gcc -m64 -O2 -fno-pie -no-pie -DFIXTURE_TEXT='"exec-ok"' \
	-DFIXTURE_STATUS=7 -o /tmp/test2/exec "$tmpdir/sample.c"

cat > "$tmpdir/mutate.c" <<'EOF'
#include <elf.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(int argc, char **argv)
{
	FILE *in;
	FILE *out;
	unsigned char *buf;
	long size;
	Elf64_Ehdr *eh;
	Elf64_Phdr *ph;
	size_t i;

	if (argc != 4)
		return (1);
	in = fopen(argv[2], "rb");
	if (!in || fseek(in, 0, SEEK_END) || (size = ftell(in)) < 0
		|| fseek(in, 0, SEEK_SET))
		return (1);
	buf = malloc((size_t)size);
	if (!buf || fread(buf, 1, (size_t)size, in) != (size_t)size)
		return (1);
	fclose(in);
	eh = (Elf64_Ehdr *)buf;
	if (!strcmp(argv[1], "arithmetic"))
		eh->e_phnum = UINT16_MAX;
	else {
		ph = (Elf64_Phdr *)(buf + eh->e_phoff);
		i = 0;
		while (i < eh->e_phnum) {
			if (!strcmp(argv[1], "no-note") && ph[i].p_type == PT_NOTE)
				ph[i].p_type = PT_NULL;
			if (!strcmp(argv[1], "no-load") && ph[i].p_type == PT_LOAD)
				ph[i].p_type = PT_NULL;
			i++;
		}
	}
	out = fopen(argv[3], "wb");
	if (!out || fwrite(buf, 1, (size_t)size, out) != (size_t)size
		|| fclose(out))
		return (1);
	free(buf);
	return (0);
}
EOF
gcc -m64 -O2 -Wall -Wextra -Werror -o "$tmpdir/mutate" "$tmpdir/mutate.c"
"$tmpdir/mutate" arithmetic /tmp/test/pie /tmp/test2/bad-phdr-arithmetic
"$tmpdir/mutate" no-note /tmp/test/pie /tmp/test2/missing-note
"$tmpdir/mutate" no-load /tmp/test/pie /tmp/test2/missing-load
cp /tmp/test/pie /tmp/test/privileged
chmod 6755 /tmp/test/privileged
cp /tmp/test/pie /tmp/test2/sparse-elf
truncate -s 300M /tmp/test2/sparse-elf

# Regular non-target files, a malformed ELF-looking file, a directory and a
# symlink must all remain byte-for-byte / structurally unchanged.
printf 'plain fixture\n' > /tmp/test/plain.txt
printf '\177ELF\002\001truncated\n' > /tmp/test2/truncated-elf
printf '\177ELF\001\001\001' > /tmp/test2/elf32
dd if=/dev/zero bs=1 count=57 status=none >> /tmp/test2/elf32
printf '\177ELF\002\001\001\000\000\000\000\000\000\000\000\000\002\000\267\000' \
	> /tmp/test2/aarch64
dd if=/dev/zero bs=1 count=44 status=none >> /tmp/test2/aarch64
mkdir /tmp/test/subdir
printf 'nested fixture\n' > /tmp/test/subdir/nested.txt
ln -s plain.txt /tmp/test/plain-link

file /tmp/test/pie | grep -q 'ELF 64-bit'
file /tmp/test2/exec | grep -q 'ELF 64-bit'
readelf -h /tmp/test/pie | grep -q 'DYN (Position-Independent Executable file)'
readelf -h /tmp/test2/exec | grep -q 'EXEC (Executable file)'
