#!/bin/sh
# Collect the license texts of everything bundled into the binaries.
# Usage: scripts/collect-licenses.sh <j2lint-ref, e.g. v1.3.0> <output-file>
# Runs in CI (needs python3, curl, tar with zstd). Fails if any source of licenses is empty.
set -eu
REF=$1 OUT=$2
PBS_RELEASE=${PBS_RELEASE:-20261201}
PYTHON_VER=${PYTHON_VER:-3.13.18}
MUSL_VER=${MUSL_VER:-1.2.5}   # musl in alpine:3.22

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# 1. j2lint and its Python dependencies, as installed by pip (license files from dist-info).
python3 -m venv "$TMP/venv"
"$TMP/venv/bin/pip" install -q "git+https://github.com/aristanetworks/j2lint@$REF"
"$TMP/venv/bin/python" - "$TMP/py-licenses.txt" <<'PY'
import sys
from importlib.metadata import distributions
out, seen = [], set()
for d in sorted(distributions(), key=lambda d: d.metadata["Name"].lower()):
    name = d.metadata["Name"]
    if name.lower() in ("pip", "setuptools", "wheel") or name in seen:
        continue
    seen.add(name)
    files = [f for f in (d.files or []) if "dist-info" in str(f)
             and f.name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "NOTICE"))]
    if not files:
        sys.exit(f"no license file found for {name}")
    out.append(f"{'=' * 72}\n{name} {d.version}  ({d.metadata.get('License-Expression') or d.metadata.get('License') or ''})\n{'=' * 72}\n")
    for f in files:
        out.append(d.locate_file(f).read_text(errors="replace").rstrip() + "\n\n")
open(sys.argv[1], "w").write("".join(out))
PY

# 2. CPython and its bundled C libraries: python-build-standalone ships their license texts.
mkdir -p "$TMP/pbs"
curl -fsSL "https://github.com/astral-sh/python-build-standalone/releases/download/${PBS_RELEASE}/cpython-${PYTHON_VER}+${PBS_RELEASE}-x86_64-unknown-linux-musl-noopt-full.tar.zst" \
  | tar -x --zstd -C "$TMP/pbs" python/licenses
[ -n "$(ls "$TMP/pbs/python/licenses")" ] || { echo "no PBS licenses found" >&2; exit 1; }

# 3. musl libc (statically linked into the Linux binaries).
curl -fsSL "https://git.musl-libc.org/cgit/musl/plain/COPYRIGHT?h=v${MUSL_VER}" > "$TMP/musl.txt"
[ -s "$TMP/musl.txt" ] || { echo "empty musl COPYRIGHT" >&2; exit 1; }

{
  echo "Third-party licenses for j2lint-static"
  echo "These components are bundled into the j2lint binaries. The macOS binaries bundle the"
  echo "Python and Python-package parts only (no musl)."
  echo
  cat "$TMP/py-licenses.txt"
  for f in "$TMP"/pbs/python/licenses/*; do
    printf '%s\n%s (python-build-standalone)\n%s\n' "$(printf '=%.0s' $(seq 72))" "$(basename "$f")" "$(printf '=%.0s' $(seq 72))"
    cat "$f"; echo; echo
  done
  printf '%s\nmusl libc %s\n%s\n' "$(printf '=%.0s' $(seq 72))" "$MUSL_VER" "$(printf '=%.0s' $(seq 72))"
  cat "$TMP/musl.txt"
} > "$OUT"
echo "wrote $OUT ($(wc -c < "$OUT") bytes)"
