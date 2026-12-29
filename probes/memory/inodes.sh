#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# What loading Tiny Core extensions costs the root file system, in inodes
# and in RAM: load them one by one, printing `df -i /` and MemAvailable
# after each. Tiny Core's /init limits the root's inodes to a third of
# MemFree in kB (about 5,700 at 32 MB), and tce-load makes one link in the
# root for every file of an extension. So a big extension can end in "No
# space left on device" while df -k still shows room. docs/memory.md has
# the story.
#
# usage: probes/memory/inodes.sh KERNEL INITRD EXTENSION ...
#   Each EXTENSION is loaded in the order given, with what its .dep names
#   (tce-load loads those first, and the counts include them).
# From the environment: MACHINE (pentium-32mb), TCZ_DIR (a folder to look
# for the extensions in, before the mirrors).

set -eu
kernel=$1 initrd=$2
shift 2
lab=$(cd "$(dirname "$0")/../.." && pwd)
probe=$(mktemp -d)
trap 'rm -rf "$probe"' EXIT
"$lab/tinycore/extensions.sh" -b -k "$kernel" ${TCZ_DIR:+-l "$TCZ_DIR"} "$probe/ext" "$@"
printf '%s\n' "$@" > "$probe/load"
cp "$lab/probes/memory/inodes.guest.sh" "$probe/run.sh"
"$lab/boot/qemu.sh" -m "${MACHINE:-pentium-32mb}" "$kernel" "$initrd" "$probe"
