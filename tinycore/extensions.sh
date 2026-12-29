#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Put extensions in a folder, with everything they depend on, so that a
# guest without a network can load them: tce-load reads NAME.tcz.dep beside
# NAME.tcz, and loads what it names from the same folder.
#
# usage: tinycore/extensions.sh [options] DIR NAME[.tcz] ...
#   -l FROM     look in this folder first: extensions of your own, or
#               another copy of official ones. Can be given more than once
#   -k KERNEL   the kernel that will run, as a file (vmlinuz) or a release
#               (6.18.35-tinycore, the default, is the official one's). Tiny
#               Core writes "alsa-modules-KERNEL.tcz" in a .dep, and
#               tce-load puts the running kernel's release there
#   -b          this kernel has its drivers built in: when an extension of
#               modules can't be found, take its line out of the .dep, or
#               tce-load would stop there
#
# What isn't in a FROM is downloaded, once, into cache/tcz/ (LAB_CACHE, from
# the environment, is another place for cache/). The mirrors:
# tinycore/mirrors.sh.
#
# Two checks:
#   - Each file against its .md5.txt, from the same place. That catches a
#     broken download.
#   - Each download against md5.db.gz, the list on Tiny Core's own site. A
#     mirror can be weeks behind, with old files that match their own old
#     .md5.txt. One that has another version is passed over.
#     TC_REFERENCE, from the environment, is another place for the list;
#     empty, there's no such check.
# That's enough for a test on an emulated computer, and not a proof of where
# a file comes from: the list comes over plain HTTP.

set -eu
lab=$(cd "$(dirname "$0")/.." && pwd)
. "$lab/tinycore/mirrors.sh"
say() { echo "extensions.sh: $*"; }
die() { say "$*" >&2; exit 1; }
usage() { sed -n 's/^# \(usage: .*\)/\1/p' "$0" >&2; exit 1; }

from='' kernel=6.18.35-tinycore built_in=no
while getopts l:k:b option; do
	case $option in
	l) from="$from$OPTARG
" ;;
	k) kernel=$OPTARG ;;
	b) built_in=yes ;;
	*) usage ;;
	esac
done
shift $((OPTIND - 1))
[ $# -ge 2 ] || usage
dir=$1
shift
[ ! -f "$kernel" ] || kernel=$("$lab/tinycore/release.sh" "$kernel")
cache=${LAB_CACHE:-$lab/cache}/tcz
mkdir -p "$dir" "$cache"
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

get() { curl -fsSL --connect-timeout 15 --retry 2 -o "$2" "$1" 2> "$work/curl.log"; }
matches() { (cd "$1" && md5sum -c --status "$2.md5.txt" 2> /dev/null); }

# current NAME.tcz: the md5 on Tiny Core's own list, or nothing.
current() {
	if [ ! -e "$work/list" ]; then
		: > "$work/list"
		reference=${TC_REFERENCE-http://repo.tinycorelinux.net}
		if [ -n "$reference" ]; then
			{ get "${reference%/}/17.x/x86/tcz/md5.db.gz" "$work/list.gz" && gzip -dc "$work/list.gz" > "$work/list"; } ||
				say "couldn't read Tiny Core's own list of versions: the mirrors' aren't checked" >&2
		fi
	fi
	awk -v name="$1" '$2 == name { print $1; exit }' "$work/list"
}

# download NAME.tcz: into the cache, with its .md5.txt and its .dep. Fails
# if no mirror has it.
download() {
	wanted=$(current "$1")
	if [ -f "$cache/$1" ] && matches "$cache" "$1" && { [ -z "$wanted" ] || grep -q "^$wanted" "$cache/$1.md5.txt"; }; then
		return 0
	fi
	found=no
	for mirror in $(mirrors); do
		url=$mirror/17.x/x86/tcz/$1
		get "$url.md5.txt" "$work/$1.md5.txt" || continue
		found=yes
		if [ -n "$wanted" ] && ! grep -q "^$wanted" "$work/$1.md5.txt"; then
			say "passed over: $mirror has another version of $1 than Tiny Core's own site"
			continue
		fi
		say "$url"
		if get "$url" "$work/$1" && matches "$work" "$1"; then
			# No .dep on the mirror: it depends on nothing.
			get "$url.dep" "$work/$1.dep" || : > "$work/$1.dep"
			mv "$work/$1" "$work/$1.md5.txt" "$work/$1.dep" "$cache/"
			return 0
		fi
		say "a broken download"
	done
	[ "$found" = no ] || die "no mirror has the current $1: they may be behind. TC_HTTP=yes adds Tiny Core's own site"
	return 1
}

# add NAME PARENT: NAME.tcz into DIR, with what it depends on. PARENT is the
# extension whose .dep names it.
#
# The shell has one set of variables for all calls of a function, and this
# one calls itself. Only $1, $2... belong to one call, so what a call needs
# later is kept there: NAME.tcz, PARENT, and NAME as the .dep wrote it.
add() {
	set -- "$(echo "${1%.tcz}" | sed "s/-KERNEL\$/-$kernel/").tcz" "$2" "${1%.tcz}"
	[ ! -f "$dir/$1" ] || return 0
	place=''
	while IFS= read -r folder; do
		if [ -n "$folder" ] && [ -z "$place" ] && [ -f "$folder/$1" ]; then place=$folder; fi
	done << FROM
$from
FROM
	if [ -n "$place" ]; then
		[ ! -f "$place/$1.md5.txt" ] || matches "$place" "$1" || die "$place/$1 doesn't match its .md5.txt"
	elif download "$1"; then
		place=$cache
	elif [ "$built_in" = yes ] && [ "$3" != "${3%-KERNEL}" ] && [ -n "$2" ]; then
		say "no $1: taken as built into the kernel"
		sed -i "/^$3/d" "$dir/$2.dep"
		return 0
	else
		die "$1 is nowhere: not in your folders (-l), nor on a mirror.${2:+ The .dep of $2 names it.} $(tail -n 1 "$work/curl.log")"
	fi
	for file in "$1" "$1.md5.txt" "$1.dep"; do
		if [ -s "$place/$file" ]; then cp "$place/$file" "$dir/"; fi
	done
	[ -f "$dir/$1.dep" ] || return 0
	# shellcheck disable=SC2046 # one name a line, some with spaces after
	set -- "$1" $(cat "$dir/$1.dep")
	while [ $# -gt 1 ]; do
		add "$2" "$1"
		name=$1
		shift 2
		set -- "$name" "$@"
	done
}
for wanted in "$@"; do add "$wanted" ''; done
