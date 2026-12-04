#!/bin/sh
# Runs INSIDE an alpine:3.22 container (see scripts/build.sh). Do not run on the host.
#
# Mounts expected:
#   /src    j2lint source checkout (read-only is fine)
#   /build  this repo's build/ directory (wrapbin/ lives here)
#   /out    output directory
#   /cache  persistent cache (Nuitka downloads + ccache), optional
#
# Env:
#   PBS_ARCH      python-build-standalone arch: x86_64 | aarch64
#   PBS_RELEASE   python-build-standalone release tag (e.g. 20261201)
#   PYTHON_VER    full CPython version in that release (e.g. 3.13.18)
#   OUT_NAME      output file name
set -eu

: "${PBS_ARCH:?}" "${PBS_RELEASE:?}" "${PYTHON_VER:?}" "${OUT_NAME:?}"
PY_MM=${PYTHON_VER%.*}   # 3.13

apk add --no-cache file gcc g++ musl-dev make binutils bash curl zstd tar ccache

# python-build-standalone, "noopt-full": libpython.a is plain gcc-linkable objects
# (the lto variants are clang bitcode), and "full" ships the static libs of every
# bundled C dependency.
PBS_URL="https://github.com/astral-sh/python-build-standalone/releases/download/${PBS_RELEASE}/cpython-${PYTHON_VER}+${PBS_RELEASE}-${PBS_ARCH}-unknown-linux-musl-noopt-full.tar.zst"
mkdir -p /pbs
curl -fsSL "$PBS_URL" | tar -x --zstd -C /pbs

PY=/pbs/python/install/bin/python3
LIBPY=/pbs/python/install/lib/libpython${PY_MM}.a

# Every stdlib C extension is built into libpython.a, so its third-party deps must
# be linked too. Nuitka has no option for extra link libs, so merge them into libpython.a.
cp "$LIBPY" /tmp/libpython-orig.a
{
  echo "CREATE /tmp/merged.a"
  echo "ADDLIB /tmp/libpython-orig.a"
  for l in bz2 crypto db edit expat ffi lzma mpdec ncursesw panelw formw sqlite3 ssl uuid z zstd; do
    echo "ADDLIB /pbs/python/build/lib/lib$l.a"
  done
  echo SAVE
  echo END
} | ar -M
cp /tmp/merged.a "$LIBPY"

# pip needs a writable tree (egg-info), so build from a copy
cp -r /src /srcw
$PY -m venv /venv
# patchelf from pip (the alpine apk 0.18.0 is buggy)
/venv/bin/pip install -q patchelf nuitka ordered-set zstandard /srcw
# markupsafe's C speedups .so breaks Nuitka's ldd step; the pure-Python fallback is used
find /venv -name "_speedups*.so" -delete
/venv/bin/pip freeze > /out/build-requirements.txt

# wrapbin/gcc adds -static to link commands; wrapbin/ldd tolerates static output.
# The wrapper must be named "gcc" and be first on PATH or Nuitka mis-detects the compiler.
export PATH=/build/wrapbin:/venv/bin:"$PATH"

# Nuitka uses ccache automatically when it is on PATH, with its cache under NUITKA_CACHE_DIR.
export NUITKA_CACHE_DIR=/cache/nuitka
# The compiler is our wrapbin/gcc script, whose mtime changes on every checkout; ccache's default
# compiler_check (mtime+size) would then miss every time. Key on the real gcc version instead.
CCACHE_COMPILERCHECK="string:$(/usr/bin/gcc -dumpfullversion)"
export CCACHE_COMPILERCHECK
mkdir -p "$NUITKA_CACHE_DIR"
CCACHE_DIR=$NUITKA_CACHE_DIR/ccache ccache --zero-stats >/dev/null

cd /tmp
# --include-data-files: j2lint discovers built-in rules by scanning rules/*.py on disk.
# --include-package jinja2/rich/markupsafe: the rule files are loaded from disk and import
# these by string, which Nuitka cannot see.
/venv/bin/python -m nuitka --jobs=2 --onefile --static-libpython=yes --assume-yes-for-downloads \
  --include-package=j2lint --include-package=jinja2 --include-package=rich --include-package=markupsafe \
  --include-package-data=j2lint --include-data-files=/srcw/j2lint/rules/*.py=j2lint/rules/ \
  --output-filename="$OUT_NAME" --output-dir=/out /srcw/j2lint/__main__.py

CCACHE_DIR=$NUITKA_CACHE_DIR/ccache ccache --show-stats -v
