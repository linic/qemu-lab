#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Make a probe that tests extensions: a folder for boot/qemu.sh, with the
# .tcz files, all they depend on, and your test. In the guest, it loads
# them as a person would, checks that no shared library is missing, and
# runs the test (extensions/guest/run.sh).
#
# usage: extensions/probe.sh [options] DIR EXTENSION.tcz ...
#
#   -t SCRIPT   the test, a shell script. Everything in its folder goes
#               with it. Without -t, loading and the libraries are the test
#   -f FILE     another file to put beside the script. Can be given more
#               than once
#   -n "NAMES"  extensions that only the test needs, such as an X server:
#               loaded last, so that a .dep which forgets one of them still
#               fails. Can be given more than once
#   -l FROM     a folder with extensions that Tiny Core doesn't have, or to
#               take instead of its own. Those beside EXTENSION.tcz are
#               found without it. Can be given more than once
#   -k KERNEL   the kernel that will run, if it isn't the official one: a
#               vmlinuz file or a release
#   -L          load nothing: the script does it, where one can see it
#   -x          put xkeys beside the script (keys/xkeys.c), which types and
#               clicks in a window of X
#   -v "A=B"    a variable for the test: TCZ_VERSION=1.2. Can be given more
#               than once
#
# Extensions come from FROM or from Tiny Core's mirrors:
# tinycore/extensions.sh. DIR is made again from nothing.

set -eu
lab=$(cd "$(dirname "$0")/.." && pwd)
say() { echo "probe.sh: $*"; }
die() { say "$*" >&2; exit 1; }
usage() { sed -n 's/^# \(usage: .*\)/\1/p' "$0" >&2; exit 1; }

script='' files='' needs='' from='' kernel='' load=yes xkeys=no variables=''
while getopts t:f:n:l:k:Lxv: option; do
	case $option in
	t) script=$OPTARG ;;
	f) files="$files$OPTARG
" ;;
	n) needs="$needs $OPTARG" ;;
	l) from="$from$OPTARG
" ;;
	k) kernel=$OPTARG ;;
	L) load=no ;;
	x) xkeys=yes ;;
	v) variables="$variables$OPTARG
" ;;
	*) usage ;;
	esac
done
shift $((OPTIND - 1))
[ $# -ge 2 ] || usage
dir=$1
shift
for file in "$@"; do
	case $file in *.tcz) ;; *) die "$file isn't a .tcz file" ;; esac
	[ -f "$file" ] || die "no file $file"
done
[ -z "$script" ] || [ -f "$script" ] || die "no script $script"
printf '%s' "$files" | while IFS= read -r file; do [ -f "$file" ] || die "no file $file"; done
# What is there now must be an earlier probe, or nothing.
if [ -e "$dir" ] && [ ! -f "$dir/tcz-test.env" ] && [ -n "$(ls -A "$dir")" ]; then
	die "$dir exists, and isn't a probe of mine: give another folder"
fi
rm -rf "${dir:?}"
# Half a folder would look like somebody else's to the next run, so nothing
# stays of one that failed.
finished=no
trap '[ "$finished" = yes ] || rm -rf "${dir:?}"' EXIT
trap 'exit 130' INT TERM
mkdir -p "$dir/test"

if [ -n "$script" ]; then
	cp -R "$(dirname "$script")/." "$dir/test/"
	[ -x "$script" ] || say "note: $script isn't executable; the guest runs it with sh"
fi
printf '%s' "$files" | while IFS= read -r file; do cp "$file" "$dir/test/"; done
if [ "$xkeys" = yes ]; then
	"$lab/keys/build.sh"
	cp "${LAB_CACHE:-$lab/cache}/xkeys/xkeys" "$dir/test/"
fi
cp "$lab"/extensions/guest/*.sh "$lab/keys/keys.tsv" "$dir/"

# The extensions, and what their .dep files bring. The folders are searched
# in this order: the extension's own, the -l ones, Tiny Core's mirrors.
# "set --" makes the list of options.
names=''
for file in "$@"; do
	name=$(basename "$file" .tcz)
	names="$names $name"
	from="$(dirname "$file")
$from"
done
names=${names# }
needs=$(echo "$needs" | tr -s ' ' '\n' | sed 's/\.tcz$//; /^$/d' | tr '\n' ' ')
set --
while IFS= read -r folder; do
	[ -z "$folder" ] || set -- "$@" -l "$folder"
done << FROM
$from
FROM
[ -z "$kernel" ] || set -- "$@" -k "$kernel"
# shellcheck disable=SC2086 # one argument for each name
"$lab/tinycore/extensions.sh" "$@" "$dir/extensions" $names $needs

# The settings, as shell code that the guest reads. Values are quoted: a
# single quote in one would end the quotes, so it's refused.
{
	echo "TCZ_NAME='${names%% *}'"
	echo "TCZ_EXTENSIONS='$names'"
	echo "TCZ_TEST_DEPS='${needs% }'"
	echo "TCZ_LOAD='$load'"
	echo "TCZ_TEST_SCRIPT='$([ -z "$script" ] || basename "$script")'"
	printf '%s' "$variables" | sed "s/=\(.*\)/='\1'/"
} > "$dir/tcz-test.env"
if grep -vqE "^[A-Z_]+='[^']*'\$" "$dir/tcz-test.env"; then
	die "a name or a variable can't be given to the guest: $(grep -vE "^[A-Z_]+='[^']*'\$" "$dir/tcz-test.env" | head -n 1)"
fi
finished=yes
say "$dir: $names, with $(find "$dir/extensions" -name '*.tcz' | wc -l) extensions in all"
