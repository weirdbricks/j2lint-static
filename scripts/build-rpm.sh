#!/bin/sh
# Wrap a built static binary in an RPM. Run on a host that has rpmbuild (EL9, AL2023, Fedora).
# Usage: scripts/build-rpm.sh <binary> <j2lint-version, e.g. 1.3.0> <outdir> <THIRD_PARTY_LICENSES file>
# Output: <outdir>/j2lint-<version>-1.<arch>.rpm
set -eu
BIN=$1 VERSION=$2 OUT=$3 LICENSES=$4
HERE=$(cd "$(dirname "$0")/.." && pwd)
case "$(uname -m)" in x86_64|aarch64) ;; *) echo "unsupported arch" >&2; exit 2;; esac

TOP=$(mktemp -d)
trap 'rm -rf "$TOP"' EXIT
mkdir -p "$TOP/src" "$OUT"
cp "$BIN" "$TOP/src/j2lint"
cp "$HERE/packaging/LICENSE.j2lint" "$TOP/src/"
cp "$LICENSES" "$TOP/src/THIRD_PARTY_LICENSES"
rpmbuild -bb "$HERE/packaging/j2lint.spec" \
  --define "_topdir $TOP/top" --define "_sourcedir $TOP/src" \
  --define "j2lint_version $VERSION"
cp "$TOP"/top/RPMS/*/j2lint-*.rpm "$OUT/"
