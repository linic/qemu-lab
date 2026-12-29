#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# The smallest RAM that a system boots in. The hard moment is early: Linux
# unpacks the initramfs while the compressed file is still in RAM, so for
# a while it needs the kernel, the compressed files and the unpacked ones.
#
# It halves the distance each time: too small, look higher; big enough,
# look lower. That takes for granted that a system that boots in some RAM
# boots in more, and it is why the answer ends with both sizes tried.
#
# usage: probes/memory/min-ram.sh KERNEL INITRD LOW HIGH [PROBE_DIR]
#   LOW and HIGH in MB: LOW must be too small, HIGH big enough
#   PROBE_DIR  what has to pass (default: run a program)
# From the environment: MACHINE (pentium3-128mb), START (tc, so that Tiny
# Core's own start-up has to fit too; or first), STEP (2 MB).

set -eu
kernel=$1 initrd=$2 low=$3 high=$4 probe=${5:-}
lab=$(cd "$(dirname "$0")/../.." && pwd)
step=${STEP:-2}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [ -z "$probe" ]; then
	probe=$work/probe
	mkdir "$probe"
	cp "$lab/probes/memory/boots.guest.sh" "$probe/run.sh"
fi

# boots MB: does it, with that much? A guest that is short of memory often
# doesn't stop, it crawls: so not too patient.
boots() {
	if RAM=$1 TIMEOUT=${TIMEOUT:-200} "$lab/boot/qemu.sh" -m "${MACHINE:-pentium3-128mb}" \
		-s "${START:-tc}" "$kernel" "$initrd" "$probe" > "$work/log-$1" 2>&1; then
		echo "$1 MB: boots, $(awk '/^MemAvailable/ { print $2 }' "$work/log-$1") kB left"
	else
		reason=$(grep -o -E 'Kernel panic.*|incomplete write|Out of memory.*|the time ran out' "$work/log-$1" | head -n 1)
		echo "$1 MB: no (${reason:-no answer})"
		return 1
	fi
}

boots "$high" || { echo "min-ram.sh: HIGH is too small already"; exit 1; }
if boots "$low"; then echo "min-ram.sh: LOW is big enough already"; exit 1; fi
while [ $((high - low)) -gt "$step" ]; do
	middle=$(((low + high) / 2))
	if boots "$middle"; then high=$middle; else low=$middle; fi
done
echo "boots in $high MB, and not in $low MB"
