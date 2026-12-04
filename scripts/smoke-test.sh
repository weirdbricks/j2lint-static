#!/bin/sh
# Smoke-test a built binary. Usage: scripts/smoke-test.sh dist/j2lint-static-x86_64
# Only runs natively; an aarch64 binary needs an aarch64 host (or qemu-user).
set -eu
BIN=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
HERE=$(cd "$(dirname "$0")/.." && pwd)
fail() { echo "FAIL: $*" >&2; exit 1; }

file "$BIN" | grep -q "statically linked" || fail "not statically linked: $(file "$BIN")"
"$BIN" --version >/dev/null || fail "--version"

# All built-in rules must be discoverable (they are loaded from disk at runtime).
n=$("$BIN" -l | grep -cE '^(├|└)── [A-Z][0-9]+ ' || true)
[ "$n" -eq 10 ] || fail "expected 10 rules from -l, got $n"

# `{%if x%}` must trigger rule S4 (this is what broke when rules were compiled away).
cd "$HERE/tests"
out=$("$BIN" bad.j2 -j || true)
echo "$out" | grep -q 'S4' || fail "bad.j2 did not report S4: $out"

echo "OK: $BIN"
