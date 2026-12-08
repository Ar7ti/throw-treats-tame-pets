#!/bin/sh
# Static gates: selene (0 errors, warnings <= baseline) + stylua --check + rojo build + Lune logic tests.
# Usage: sh tools/check.sh   (from the repo root; Windows: run in Git Bash)
set -u
cd "$(dirname "$0")/.."
BASELINE_WARNINGS=0
OUT="${TMPDIR:-/tmp}/tt-check.$$"
mkdir -p "$OUT"
status=0

summary=$(selene --display-style quiet src tools/build 2>&1 | tail -5)
errors=$(echo "$summary" | sed -n 's/^\([0-9]*\) errors$/\1/p')
warnings=$(echo "$summary" | sed -n 's/^\([0-9]*\) warnings$/\1/p')
parse=$(echo "$summary" | sed -n 's/^\([0-9]*\) parse errors$/\1/p')
errors=${errors:-0}; warnings=${warnings:-0}; parse=${parse:-0}
errors=$((errors + parse))
echo "selene: $errors errors, $warnings warnings (baseline $BASELINE_WARNINGS)"
if [ "$errors" -ne 0 ]; then selene --display-style quiet src tools/build | grep "error\[" ; status=1; fi
if [ "$warnings" -gt "$BASELINE_WARNINGS" ]; then echo "selene: warnings grew above the baseline"; status=1; fi

if command -v stylua >/dev/null 2>&1; then
	if stylua --check src tests tools/build >/dev/null 2>&1; then echo "stylua: ok"; else echo "stylua: FAILED (run: stylua src tests tools/build)"; status=1; fi
else
	echo "stylua: not installed yet"
fi

if rojo build default.project.json -o "$OUT/place.rbxl" >/dev/null 2>"$OUT/err.txt"; then
	echo "rojo build: ok"
else
	echo "rojo build: FAILED"; cat "$OUT/err.txt"; status=1
fi

if [ -f tests/run.luau ] && command -v lune >/dev/null 2>&1; then
	if lune run tests/run; then echo "lune tests: ok"; else echo "lune tests: FAILED"; status=1; fi
else
	echo "lune tests: not set up yet"
fi

rm -rf "$OUT"
[ $status -eq 0 ] && echo "check: PASS" || echo "check: FAIL"
exit $status
