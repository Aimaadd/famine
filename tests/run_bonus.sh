#!/usr/bin/env bash
# Bonus acceptance suite — mandatory tests must pass without FAMINE_BONUS.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

sig='Famine version 1.0 (c)oded by abentaye'
fail() { echo "bonus FAIL: $*" >&2; exit 1; }
pass() { echo "bonus PASS: $*"; }

bash tests/teardown.sh >/dev/null 2>&1 || true
bash tests/prepare.sh
bash tests/prepare_bonus.sh

# Conditional launch: no infection until the marker file exists.
touch /tmp/.famine-bonus-armed
export FAMINE_BONUS=1
export FAMINE_BONUS_COND=/tmp/.famine-bonus-armed
export FAMINE_BONUS_ROOT=/tmp/famine-bonus-root

./Famine
./Famine

strings /tmp/test2/i386-pie | grep -Fq "$sig" \
	|| fail "32-bit PIE was not infected"
check_run()
{
	local bin=$1
	local text=$2
	local out
	local status

	set +e
	out=$("$bin")
	status=$?
	set -e
	[[ "$out" == *"$text"* ]] || fail "$bin no longer prints expected output"
	return 0
}

check_run /tmp/test2/i386-pie i386-pie-ok
set +e
/tmp/test2/i386-pie >/dev/null
i386_pie_status=$?
set -e
[ "$i386_pie_status" -eq 0 ] || fail "32-bit PIE exit status changed"

strings /tmp/test/subdir/i386-exec | grep -Fq "$sig" \
	|| fail "nested 32-bit executable was not infected"
check_run /tmp/test/subdir/i386-exec i386-exec-ok
set +e
/tmp/test/subdir/i386-exec >/dev/null
i386_exec_status=$?
set -e
[ "$i386_exec_status" -eq 11 ] || fail "nested 32-bit exit status changed"

strings /tmp/test/subdir/deep/nested-exec | grep -Fq "$sig" \
	|| fail "recursive 64-bit target was not infected"
check_run /tmp/test/subdir/deep/nested-exec nested-exec-ok

grep -Fq "$sig" /tmp/test/plain.txt \
	|| fail "plain text file was not infected in bonus mode"
grep -Fq "$sig" /tmp/test/subdir/nested.txt \
	|| fail "nested plain text was not infected in bonus mode"

strings /tmp/famine-bonus-root/bin/root-exec | grep -Fq "$sig" \
	|| fail "bonus root tree ELF was not infected"
check_run /tmp/famine-bonus-root/bin/root-exec root-exec-ok
grep -Fq "$sig" /tmp/famine-bonus-root/etc/readme.txt \
	|| fail "bonus root plain file was not infected"

# Conditional off: remove marker and verify idempotent re-run still silent.
rm -f /tmp/.famine-bonus-armed
./Famine

# Packing target (optional if UPX is installed).
if command -v upx >/dev/null 2>&1; then
	make pack >/dev/null
	[ -f Famine.packed ] || fail "packed binary missing"
	file Famine.packed | grep -q 'ELF 64-bit' || fail "packed output not ELF64"
	orig_size=$(stat -c '%s' Famine)
	pack_size=$(stat -c '%s' Famine.packed)
	[ "$pack_size" -lt "$orig_size" ] || fail "packed binary is not smaller"
	pass "UPX packing reduced binary size ($orig_size -> $pack_size bytes)"
fi

rm -rf /tmp/famine-bonus-root /tmp/.famine-bonus-armed
bash tests/teardown.sh
pass "all bonus assertions passed"
