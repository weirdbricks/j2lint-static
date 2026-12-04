# j2lint-static

Automation that builds [aristanetworks/j2lint](https://github.com/aristanetworks/j2lint)
into a single static binary (Nuitka onefile, python-build-standalone on musl).

## Status

- [x] Static binary for x86_64
- [x] Static binary for aarch64 (built and smoke-tested on a native arm runner)
- [x] RPMs for both architectures (tested on EL9 and Amazon Linux 2023 in CI)
- [ ] macOS binaries (x86_64, arm64), Nuitka onefile, not fully static (macOS has no static executables); pending first green run

## Build

    scripts/build.sh x86_64          # or aarch64 on an arm host; needs podman or docker; ~10+ min, RAM heavy
    scripts/smoke-test.sh dist/j2lint-static-x86_64

Overrides: `J2LINT_REF` (default v1.3.0), `PBS_RELEASE`, `PYTHON_VER`.
CI (`.github/workflows/build.yml`) does the same and uploads the binary as an artifact.

## How it works

Nuitka does not support fully static builds of a standard Python out of the box, so the build
does a few extra things (details in the comments of `build/build.sh`):

- uses a musl build of Python from python-build-standalone and merges its bundled C libraries
  into `libpython.a`
- wraps gcc so every link step gets `-static`
- includes j2lint's rule files and the packages they import by name, which Nuitka cannot detect
- removes markupsafe's C speedups (pure-Python fallback is used)
- caches compiled C objects with ccache, so repeat CI builds take about 1.5 minutes instead of 8
