# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
# Which system, kernel and processor is this, and who runs the probe?
if [ -r /etc/os-release ]; then
	# shellcheck disable=SC1091 # the guest's own
	. /etc/os-release
fi
echo "system: ${PRETTY_NAME:-no os-release}"
echo "kernel: $(uname -srm)"
echo "user: $(id -un)"
grep -m 1 "model name" /proc/cpuinfo
grep MemAvailable /proc/meminfo
# A file for the host, where there's a disk to leave it on.
if [ -n "$LAB_ARTIFACTS" ]; then uname -r > "$LAB_ARTIFACTS/kernel.txt"; fi
