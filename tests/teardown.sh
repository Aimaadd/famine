#!/usr/bin/env bash
# Remove only directories created by tests/prepare.sh.
set -euo pipefail

marker='.famine-coursework-fixture'
for dir in /tmp/test /tmp/test2; do
	if [ ! -e "$dir" ] && [ ! -L "$dir" ]; then
		continue
	fi
	if [ -d "$dir" ] && [ ! -L "$dir" ] \
		&& [ "$(cat "$dir/$marker" 2>/dev/null || true)" = "$marker" ]; then
		rm -rf -- "$dir"
	else
		echo "refusing to remove non-fixture $dir" >&2
		exit 1
	fi
done
