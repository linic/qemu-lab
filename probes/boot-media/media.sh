#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Put a kernel and an initramfs in one hybrid ISO, then boot it as a CD,
# as a hard disk and as a USB stick, and check that the system it starts
# can read it too.
#
# usage: probes/boot-media/media.sh KERNEL INITRD [KIND ...]
#   KIND: cd, disk or usb (default: all three)
# From the environment: MACHINE (pentium3-128mb).

set -eu
kernel=$1 initrd=$2
shift 2
[ $# -gt 0 ] || set -- cd disk usb
lab=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/probe"
cp "$lab/probes/boot-media/media.guest.sh" "$work/probe/run.sh"

# The lab's guest scripts go in the initramfs before the image is made:
# from a medium, the boot loader reads it, not QEMU.
"$lab/boot/initrd.sh" -s first -o raw "$initrd" "$work/probe" "$work/initrd.gz"
"$lab/probes/boot-media/make-iso.sh" "$kernel" "$work/initrd.gz" "$work/lab.iso" "$("$lab/boot/initrd.sh" -w first)"

failed=0
for kind in "$@"; do
	"$lab/boot/qemu.sh" -m "${MACHINE:-pentium3-128mb}" -s first -o raw -b "$kind:$work/lab.iso" "$work/probe" || failed=1
done
exit "$failed"
