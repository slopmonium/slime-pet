#!/usr/bin/env bash
# Runs every test in tests/ with the Godot editor, headless (no window).
#
#   GODOT=/path/to/godot tests/run.sh [name ...]
#
# Each test is a script that runs the game and prints "ok"/"FAIL" lines and
# then FAILS=<count>. A test passes if it prints FAILS=0 and no script errors.
# Tests start from a fresh save and put yours back after. They seed the
# random numbers (1, or $TEST_SEED), so a run is the same every time.
# tests/.gdignore keeps them out of exports and the build profile.
set -uo pipefail

godot=${GODOT:-godot}
cd "$(dirname "$0")/.."
if [ $# -gt 0 ]; then
	names=("$@")
else
	names=()
	for f in tests/*.gd; do
		names+=("$(basename "$f" .gd)")
	done
fi

failed=0
for name in "${names[@]}"; do
	start=$SECONDS
	out=$(timeout 600 "$godot" --headless --fixed-fps 60 --path . --script "res://tests/$name.gd" 2>&1)
	took=$((SECONDS - start))
	if grep -q "^FAILS=0$" <<<"$out" && ! grep -q "SCRIPT ERROR" <<<"$out"; then
		echo "ok   $name (${took}s)"
	else
		echo "FAIL $name (${took}s)"
		grep -E "^FAIL |SCRIPT ERROR|^FAILS=" <<<"$out" | sed 's/^/     /'
		failed=1
	fi
done
exit $failed
