#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Download the two files that a Tiny Core boots from into DIR (default
# cache/tinycore): vmlinuz, its kernel, and core.gz, everything else.
#
# usage: tinycore/download.sh [DIR]
#          the official Tiny Core 17.1, 32-bit
#        tinycore/download.sh DIR SOURCES
#          a system made like it: SOURCES is a file with a line
#          "FILE SHA256 URL [URL...]" for vmlinuz, then one for each piece
#          of its core.gz. A release that comes as rootfs.gz and modules.gz
#          is two pieces. Linux unpacks archives that follow each other, so
#          DIR/core.gz is the pieces, one after the other. A URL can be a
#          file:// on this computer
#
# Every file is checked against its sha256. So a test means the same thing
# next year, and it doesn't matter which mirror answered.

set -eu
lab=$(cd "$(dirname "$0")/.." && pwd)
. "$lab/tinycore/mirrors.sh"
dir=${1:-$lab/cache/tinycore}

if [ $# -lt 2 ]; then
	# Tiny Core moves a release from release/ to archive/ when the next one
	# comes out.
	get() {
		file=$1 sum=$2
		set --
		for mirror in $(mirrors); do
			set -- "$@" "$mirror/17.x/x86/release/distribution_files/$file" \
				"$mirror/17.x/x86/archive/17.1/distribution_files/$file"
		done
		"$lab/tools/fetch.sh" "$dir/$file" "$sum" "$@"
	}
	get vmlinuz ca30b6d7c0a279841c3237acd1d47705a7d392b186f0f7e80ff5d0dcca5dbfa1
	get core.gz 59b6c67a532340a8432fa6aeb3f3af62ade95d69ba8d2557f54468bae241a750
	exit
fi

sources=$2
[ -f "$sources" ] || { echo "download.sh: no file $sources" >&2; exit 1; }
mkdir -p "$dir/pieces"
: > "$dir/core.gz.new"
while read -r file sum urls; do
	case $file in '' | '#'*) continue ;; esac
	[ -n "$urls" ] || { echo "download.sh: $sources: \"$file\" needs a sha256 and a URL" >&2; exit 1; }
	# shellcheck disable=SC2086 # one argument for each URL
	"$lab/tools/fetch.sh" "$dir/pieces/$file" "$sum" $urls
	if [ "$file" = vmlinuz ]; then
		cp "$dir/pieces/vmlinuz" "$dir/vmlinuz"
	else
		cat "$dir/pieces/$file" >> "$dir/core.gz.new"
	fi
done < "$sources"
[ -f "$dir/vmlinuz" ] || { echo "download.sh: $sources has no line for vmlinuz" >&2; exit 1; }
[ -s "$dir/core.gz.new" ] || { echo "download.sh: $sources has no line for core.gz or its pieces" >&2; exit 1; }
mv "$dir/core.gz.new" "$dir/core.gz"
