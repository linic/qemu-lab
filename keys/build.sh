#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Compile keys/xkeys.c for Tiny Core, in Tiny Core: boot it, load its
# compiler, and take the program back. So it's linked with the libraries
# that it will find in a guest, and needs no compiler for 32 bits on this
# computer. It's done once, in about a minute, and kept in
# cache/xkeys/xkeys (LAB_CACHE, from the environment, is another place for
# cache/). It's compiled again when xkeys.c changes.
#
# usage: keys/build.sh [FILE.c]
#   FILE.c   another program that only needs libX11: it goes to
#            cache/FILE/FILE

set -eu
lab=$(cd "$(dirname "$0")/.." && pwd)
cache=${LAB_CACHE:-$lab/cache}
source=${1:-$lab/keys/xkeys.c}
name=$(basename "$source" .c)
kept=$cache/$name
if [ -x "$kept/$name" ] && cmp -s "$source" "$kept/$name.c"; then exit 0; fi
echo "build.sh: compiling $name.c in Tiny Core, once"
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
needs='gcc glibc_base-dev linux-6.18_api_headers libX11-dev'
"$lab/tinycore/download.sh" "$cache/tinycore"
# shellcheck disable=SC2086 # one argument for each name
"$lab/tinycore/extensions.sh" "$work/probe/ext" $needs
echo "$needs" > "$work/probe/load"
cp "$source" "$work/probe/"
cp "$lab/keys/build.guest.sh" "$work/probe/run.sh"
RAM=256 "$lab/boot/qemu.sh" -m pentium3-128mb -d "$work/out" "$cache/tinycore/vmlinuz" "$cache/tinycore/core.gz" "$work/probe"
mkdir -p "$kept"
cp "$work/out/artifacts/$name" "$kept/$name"
chmod 755 "$kept/$name"
cp "$source" "$kept/$name.c"
