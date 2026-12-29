#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Extensions on an NFS share, through core.mk. NFS_DIR is a folder that this
# computer's NFS server shares: docs/network.md.

set -u
cd "$(dirname "$0")/.." || exit 1
. tests/check.sh
[ -n "${NFS_DIR:-}" ] || { echo "nfs.sh: set NFS_DIR, the folder that your NFS server shares: docs/network.md" >&2; exit 1; }
tinycore/download.sh cache/tinycore || exit 1
work=$(mktemp -d)
trap 'rm -rf "$log" "${work:?}"' EXIT
printf 'QEMU_SYSTEM = %s\ninclude %s/core.mk\n' "$PWD/cache/tinycore" "$PWD" > "$work/Makefile"
check 0 "the host sees both files" "an extension from NFSv3" make -C "$work" boot-nfs NFS_DIR="$NFS_DIR"
check 2 "NFSv3 failed\|NFSv3o failed" "17.1 can't mount it with an option" make -C "$work" boot-nfs NFS_DIR="$NFS_DIR" NFS_VERSIONS=3o
for kept in "$NFS_DIR"/tinycore-*-nfs3o; do [ ! -d "$kept" ] || rm -rf "${kept:?}"; done
results
