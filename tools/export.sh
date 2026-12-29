#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Copy the part of the lab that boots (boot/, keys/, machines/, tinycore/)
# into another repository, with the commit it comes from and a checksum of
# each file. That repository can then test with no submodule, and notice a
# copy that was edited in place:
#
#   cd qemu-lab-copy && sha256sum -c --quiet SHA256SUMS
#
# A change belongs here, in the lab; then export again.
#
# usage: tools/export.sh DIR      (DIR is replaced, if it's such a copy)

set -eu
lab=$(cd "$(dirname "$0")/.." && pwd)
dir=$1
if [ -e "$dir" ] && [ ! -f "$dir/COMMIT" ]; then
	echo "export.sh: $dir exists and isn't a copy of the lab (no COMMIT file)" >&2
	exit 1
fi
if [ -n "$(git -C "$lab" status --porcelain)" ]; then
	echo "export.sh: commit the lab's changes first: a copy names its commit" >&2
	exit 1
fi
rm -rf "$dir"
mkdir -p "$dir"
# git archive only takes what is committed, so no cache/ and no leftovers.
git -C "$lab" archive HEAD boot keys machines tinycore tools/fetch.sh LICENSES | tar -x -C "$dir"
git -C "$lab" rev-parse HEAD > "$dir/COMMIT"
# shellcheck disable=SC2094 # SHA256SUMS leaves itself out
(cd "$dir" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | xargs sha256sum > SHA256SUMS)
echo "export.sh: $dir is the lab at $(git -C "$lab" log -1 --format='%h, %s')"
