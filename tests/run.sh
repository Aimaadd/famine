#!/usr/bin/env bash
# End-to-end acceptance using disposable, locally compiled fixtures.
set -euo pipefail

cd "$(dirname "$0")/.."

fail()
{
	echo "$*" >&2
	exit 1
}

cleanup()
{
	if [ -n "${symlink_root:-}" ]; then
		[ "$(readlink /tmp/test 2>/dev/null || true)" = "$symlink_root/one" ] \
			&& rm -f /tmp/test
		[ "$(readlink /tmp/test2 2>/dev/null || true)" = "$symlink_root/two" ] \
			&& rm -f /tmp/test2
		rm -rf -- "$symlink_root"
	fi
	bash tests/teardown.sh >/dev/null 2>&1 || true
}

run_silent()
{
	local stdout_file stderr_file

	stdout_file=$(mktemp)
	stderr_file=$(mktemp)
	"$@" >"$stdout_file" 2>"$stderr_file" \
		|| fail "Famine returned failure"
	[ ! -s "$stdout_file" ] && [ ! -s "$stderr_file" ] \
		|| fail "Famine produced output"
	rm -f "$stdout_file" "$stderr_file"
}

check_injected_segment()
{
	local file=$1
	local original_size=$2
	local payload_size=$3
	local line entry candidate candidate_offset
	local seg_offset seg_vaddr seg_filesz seg_memsz

	line=
	while IFS= read -r candidate; do
		read -r _ candidate_offset _ <<< "$candidate"
		if ((candidate_offset == original_size)); then
			line=$candidate
		fi
	done < <(readelf -lW "$file" | awk '$1 == "LOAD"')
	[ -n "$line" ] || fail "$file has no LOAD at its original EOF"
	read -r _ seg_offset seg_vaddr _ seg_filesz seg_memsz flag_r flag_x align \
		<<< "$line"
	((seg_offset == original_size)) || fail "$file payload offset changed"
	((seg_filesz == payload_size)) \
		|| fail "$file payload filesz is wrong"
	((seg_memsz == seg_filesz)) || fail "$file payload memsz is wrong"
	[ "$flag_r" = R ] && [ "$flag_x" = E ] \
		|| fail "$file payload segment is not R+X"
	[ "$align" = 0x1000 ] || fail "$file payload alignment is wrong"
	(( (seg_vaddr - seg_offset) % 0x1000 == 0 )) \
		|| fail "$file LOAD alignment congruence is invalid"
	entry=$(readelf -h "$file" | awk '/Entry point/ {print $NF}')
	((entry == seg_vaddr)) || fail "$file entry does not target payload"
}

[ -x ./Famine ] || fail "build first: ./Famine missing"
trap cleanup EXIT

# Empty/missing target directories are silent no-ops.
bash tests/teardown.sh
run_silent ./Famine

# The top-level mandated directories themselves must never be followed.
symlink_root=$(mktemp -d /tmp/famine-dir-symlink.XXXXXX)
mkdir "$symlink_root/one" "$symlink_root/two"
printf 'outside one\n' > "$symlink_root/one/guard"
printf 'outside two\n' > "$symlink_root/two/guard"
outside_one_hash=$(sha256sum "$symlink_root/one/guard" | awk '{print $1}')
outside_two_hash=$(sha256sum "$symlink_root/two/guard" | awk '{print $1}')
ln -s "$symlink_root/one" /tmp/test
ln -s "$symlink_root/two" /tmp/test2
run_silent ./Famine
[ "$(sha256sum "$symlink_root/one/guard" | awk '{print $1}')" \
	= "$outside_one_hash" ] || fail "directory symlink one was followed"
[ "$(sha256sum "$symlink_root/two/guard" | awk '{print $1}')" \
	= "$outside_two_hash" ] || fail "directory symlink two was followed"
rm -f /tmp/test /tmp/test2
rm -rf -- "$symlink_root"
symlink_root=

bash tests/prepare.sh
signature='Famine version 1.0 (c)oded by abentaye'
payload_size=$((${#signature} + 6))
pie_size=$(stat -c %s /tmp/test/pie)
exec_size=$(stat -c %s /tmp/test2/exec)
pie_mode=$(stat -c %a /tmp/test/pie)
exec_mode=$(stat -c %a /tmp/test2/exec)
plain_hash=$(sha256sum /tmp/test/plain.txt | awk '{print $1}')
bad_hash=$(sha256sum /tmp/test2/truncated-elf | awk '{print $1}')
elf32_hash=$(sha256sum /tmp/test2/elf32 | awk '{print $1}')
arm_hash=$(sha256sum /tmp/test2/aarch64 | awk '{print $1}')
arithmetic_hash=$(sha256sum /tmp/test2/bad-phdr-arithmetic | awk '{print $1}')
missing_note_hash=$(sha256sum /tmp/test2/missing-note | awk '{print $1}')
missing_load_hash=$(sha256sum /tmp/test2/missing-load | awk '{print $1}')
nested_hash=$(sha256sum /tmp/test/subdir/nested.txt | awk '{print $1}')

run_silent ./Famine

for file in /tmp/test/pie /tmp/test2/exec /tmp/test/privileged; do
	count=$(grep -aoF "$signature" "$file" | wc -l | tr -d '[:space:]')
	[ "$count" = 1 ] || fail "$file does not contain exactly one signature"
done
[ "$(/tmp/test/pie)" = pie-ok ] || fail "infected PIE behavior changed"
set +e
exec_output=$(/tmp/test2/exec)
exec_status=$?
set -e
[ "$exec_output" = exec-ok ] && [ "$exec_status" -eq 7 ] \
	|| fail "infected ET_EXEC behavior changed"

[ "$(stat -c %s /tmp/test/pie)" -eq $((pie_size + payload_size)) ] \
	|| fail "PIE growth does not equal payload size"
[ "$(stat -c %s /tmp/test2/exec)" -eq $((exec_size + payload_size)) ] \
	|| fail "ET_EXEC growth does not equal payload size"
[ "$(stat -c %a /tmp/test/pie)" = "$pie_mode" ] \
	|| fail "PIE mode changed"
[ "$(stat -c %a /tmp/test2/exec)" = "$exec_mode" ] \
	|| fail "ET_EXEC mode changed"
[ "$(stat -c %a /tmp/test/privileged)" = 755 ] \
	|| fail "privilege bits were not safely cleared"
[ "$(/tmp/test/privileged)" = pie-ok ] \
	|| fail "privileged fixture behavior changed"
check_injected_segment /tmp/test/pie "$pie_size" "$payload_size"
check_injected_segment /tmp/test2/exec "$exec_size" "$payload_size"

[ "$(sha256sum /tmp/test/plain.txt | awk '{print $1}')" = "$plain_hash" ] \
	|| fail "plain file was modified"
[ "$(sha256sum /tmp/test2/truncated-elf | awk '{print $1}')" = "$bad_hash" ] \
	|| fail "malformed ELF was modified"
[ "$(sha256sum /tmp/test2/elf32 | awk '{print $1}')" = "$elf32_hash" ] \
	|| fail "ELF32 non-target was modified"
[ "$(sha256sum /tmp/test2/aarch64 | awk '{print $1}')" = "$arm_hash" ] \
	|| fail "foreign-architecture ELF was modified"
[ "$(sha256sum /tmp/test2/bad-phdr-arithmetic | awk '{print $1}')" \
	= "$arithmetic_hash" ] || fail "overflowing phdr ELF was modified"
[ "$(sha256sum /tmp/test2/missing-note | awk '{print $1}')" \
	= "$missing_note_hash" ] || fail "ELF without PT_NOTE was modified"
[ "$(sha256sum /tmp/test2/missing-load | awk '{print $1}')" \
	= "$missing_load_hash" ] || fail "ELF without PT_LOAD was modified"
[ "$(stat -c %s /tmp/test2/sparse-elf)" -eq $((300 * 1024 * 1024)) ] \
	|| fail "oversized sparse ELF was modified"
if grep -aqF "$signature" /tmp/test2/sparse-elf; then
	fail "oversized sparse ELF was signed"
fi
[ "$(sha256sum /tmp/test/subdir/nested.txt | awk '{print $1}')" = "$nested_hash" ] \
	|| fail "nested file was modified"
[ -L /tmp/test/plain-link ] \
	&& [ "$(readlink /tmp/test/plain-link)" = plain.txt ] \
	|| fail "symlink was modified"

# A second pass must be a complete no-op.
pie_hash=$(sha256sum /tmp/test/pie | awk '{print $1}')
exec_hash=$(sha256sum /tmp/test2/exec | awk '{print $1}')
run_silent ./Famine
[ "$(sha256sum /tmp/test/pie | awk '{print $1}')" = "$pie_hash" ] \
	|| fail "second pass changed PIE"
[ "$(sha256sum /tmp/test2/exec | awk '{print $1}')" = "$exec_hash" ] \
	|| fail "second pass changed ET_EXEC"

# A forced short staging write must leave the original and no temp artifact.
bash tests/teardown.sh
bash tests/prepare.sh
pie_hash=$(sha256sum /tmp/test/pie | awk '{print $1}')
stdout_file=$(mktemp)
stderr_file=$(mktemp)
(ulimit -f 1; ./Famine) >"$stdout_file" 2>"$stderr_file" \
	|| fail "write-failure run returned failure"
[ ! -s "$stdout_file" ] && [ ! -s "$stderr_file" ] \
	|| fail "write-failure run produced output"
rm -f "$stdout_file" "$stderr_file"
[ "$(sha256sum /tmp/test/pie | awk '{print $1}')" = "$pie_hash" ] \
	|| fail "failed staging write changed original"
if compgen -G '/tmp/test/.famine.tmp.*' >/dev/null; then
	fail "failed staging write left a temp file"
fi

# A cooperating concurrent writer holding the file lock must be skipped.
lock_ready=$(mktemp)
rm -f "$lock_ready"
(flock -x 9; : > "$lock_ready"; sleep 2) 9</tmp/test/pie &
lock_pid=$!
for _ in $(seq 1 100); do
	[ -e "$lock_ready" ] && break
	sleep 0.01
done
[ -e "$lock_ready" ] || fail "could not acquire fixture lock"
pie_hash=$(sha256sum /tmp/test/pie | awk '{print $1}')
run_silent ./Famine
[ "$(sha256sum /tmp/test/pie | awk '{print $1}')" = "$pie_hash" ] \
	|| fail "locked file was modified"
wait "$lock_pid"
rm -f "$lock_ready"

echo "all assertions passed"
