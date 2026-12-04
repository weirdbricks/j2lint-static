# j2lint-static

Automation that builds [aristanetworks/j2lint](https://github.com/aristanetworks/j2lint)
into a single static binary (Nuitka onefile, python-build-standalone on musl).

Status: 1) x86_64 static binary - done. 2) aarch64 - todo. 3) RPMs - todo.

## Build

    scripts/build.sh x86_64          # needs podman or docker; ~10+ min, RAM heavy
    scripts/smoke-test.sh dist/j2lint-static-x86_64

Overrides: `J2LINT_REF` (default v1.3.0), `PBS_RELEASE`, `PYTHON_VER`.
CI (`.github/workflows/build.yml`) does the same and uploads the binary as an artifact.

## Why the build looks odd

See `build/build.sh` comments. In short: libpython.a plus every bundled C dependency is merged
into one archive, gcc is wrapped to add `-static`, j2lint's on-disk rules and string-imported
packages are included explicitly, and markupsafe's C speedups are removed.
