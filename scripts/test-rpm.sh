#!/bin/sh
# Install an RPM and check the installed binary. Run as root on the target distro.
# Usage: scripts/test-rpm.sh <rpm-file>
set -eu
RPM=$1
HERE=$(cd "$(dirname "$0")/.." && pwd)
fail() { echo "FAIL: $*" >&2; exit 1; }

dnf -y install file >/dev/null   # needed by smoke-test.sh
dnf -y install "$RPM"
rpm -q j2lint
[ "$(rpm -q --requires j2lint | grep -vc '^rpmlib(')" -eq 0 ] || fail "unexpected dependencies: $(rpm -q --requires j2lint)"
rpm -V j2lint || fail "rpm -V"
rpm -qL j2lint | grep -q "/LICENSE$" || fail "license file missing"
rpm -qL j2lint | grep -q THIRD_PARTY_LICENSES || fail "third-party licenses missing"
"$HERE/scripts/smoke-test.sh" /usr/bin/j2lint
dnf -y remove j2lint
[ ! -e /usr/bin/j2lint ] || fail "binary left after removal"
echo "OK: $RPM"
