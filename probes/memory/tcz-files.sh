#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# The extensions of a folder by the number of files each holds (its
# .tcz.list), most first: each file is an inode in the root once
# tce-load has linked it there (inodes.sh measures it, this
# predicts it without booting anything).
#
# usage: probes/memory/tcz-files.sh TCZ_DIR [HOW_MANY]

set -eu
dir=$1
for f in "$dir"/*.tcz.list; do
	printf '%6d  %s\n' "$(wc -l < "$f")" "$(basename "$f" .list)"
done | sort -rn | head -n "${2:-20}"
