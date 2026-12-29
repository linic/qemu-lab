#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Print the release of a kernel file, what "uname -r" says once it runs:
# 6.18.35-tinycore. Extensions with kernel modules have it in their names.
#
# A PC's kernel file (a "bzImage") starts with a header that the boot
# loader reads. At 526 (0x20e), two bytes say where the version's text is,
# counted from 512.
#
# usage: tinycore/release.sh VMLINUZ

set -eu
[ "$(dd if="$1" bs=1 skip=514 count=4 2> /dev/null)" = HdrS ] || { echo "release.sh: $1 isn't a PC's kernel" >&2; exit 1; }
at=$(od -A n -t u2 -j 526 -N 2 "$1" | tr -d ' ')
dd if="$1" bs=1 skip=$((at + 512)) count=100 2> /dev/null | tr '\0' '\n' | head -n 1 | cut -d ' ' -f 1
