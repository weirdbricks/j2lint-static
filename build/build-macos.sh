#!/bin/sh
# Runs NATIVELY on a GitHub macOS runner (never on a developer laptop; see CI job "macos").
# macOS has no fully static executables: the result links only Apple system libraries
# (libSystem etc.), everything else, including Python, is inside the onefile.
# Usage: build/build-macos.sh <j2lint-source-dir> <output-file>
# Needs python3 (3.13 from actions/setup-python) and Xcode command line tools (preinstalled).
set -eu
SRC=$(cd "$1" && pwd)
mkdir -p "$(dirname "$2")"
OUT=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
WORKDIR=$(mktemp -d)
cp -R "$SRC" "$WORKDIR/src"
python3 -m venv "$WORKDIR/venv"
"$WORKDIR/venv/bin/pip" install -q nuitka ordered-set zstandard "$WORKDIR/src"
cd "$WORKDIR"
"$WORKDIR/venv/bin/python" -m nuitka --jobs=3 --onefile --assume-yes-for-downloads \
  --include-package=j2lint --include-package=jinja2 --include-package=rich --include-package=markupsafe \
  --include-package-data=j2lint --include-data-files="$WORKDIR/src/j2lint/rules/*.py=j2lint/rules/" \
  --output-filename="$(basename "$OUT")" --output-dir="$WORKDIR/out" "$WORKDIR/src/j2lint/__main__.py"
mkdir -p "$(dirname "$OUT")"
cp "$WORKDIR/out/$(basename "$OUT")" "$OUT"
