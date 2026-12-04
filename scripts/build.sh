#!/bin/sh
# Host-side driver: clones j2lint and runs build/build.sh inside alpine:3.22.
# Usage: scripts/build.sh [x86_64|aarch64]      (default x86_64)
# Works with podman or docker. Output: dist/j2lint-static-<arch>
set -eu

ARCH=${1:-x86_64}
J2LINT_REF=${J2LINT_REF:-v1.3.0}
PBS_RELEASE=${PBS_RELEASE:-20261201}
PYTHON_VER=${PYTHON_VER:-3.13.18}

case "$ARCH" in x86_64|aarch64) ;; *) echo "unsupported arch: $ARCH" >&2; exit 2;; esac

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$ROOT/work
DIST=$ROOT/dist
CACHE=${CACHE_DIR:-$ROOT/cache/$ARCH}
mkdir -p "$WORK" "$DIST/$ARCH" "$CACHE"

if [ ! -d "$WORK/j2lint-src" ]; then
  git clone --quiet https://github.com/aristanetworks/j2lint "$WORK/j2lint-src"
fi
git -C "$WORK/j2lint-src" fetch --quiet --tags
git -C "$WORK/j2lint-src" checkout --quiet --force "$J2LINT_REF"

if command -v podman >/dev/null 2>&1; then CTR=podman; else CTR=docker; fi

"$CTR" run --rm \
  -v "$WORK/j2lint-src:/src:ro,Z" \
  -v "$ROOT/build:/build:ro,Z" \
  -v "$DIST/$ARCH:/out:Z" \
  -v "$CACHE:/cache:Z" \
  -e PBS_ARCH="$ARCH" -e PBS_RELEASE="$PBS_RELEASE" -e PYTHON_VER="$PYTHON_VER" \
  -e OUT_NAME="j2lint-static-$ARCH" \
  docker.io/library/alpine:3.22 sh /build/build.sh

# Nuitka leaves build dirs next to the binary; keep only the artifact.
cp "$DIST/$ARCH/j2lint-static-$ARCH" "$DIST/j2lint-static-$ARCH"
echo "built: $DIST/j2lint-static-$ARCH"
