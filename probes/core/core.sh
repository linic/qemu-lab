#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: 2026 linic <linic@hotmail.ca>
#
# Does everything in this core.gz work? Boot it, and start each program
# that Tiny Core 17.1's core.gz is made of. For whoever changes one: a
# remaster, a rebuilt library, a kernel of your own.
#
# usage: probes/core/core.sh [options] KERNEL INITRD
#   -c CHECKS   a file with more checks, for what your system changes:
#                 check "sudo is 1.9" sh -c 'sudo -V | grep -q 1.9'
#               "check NAME COMMAND..." passes when COMMAND succeeds
#   -f FILE     a file for them to use: it's in $LAB. Can be given more than
#               once
#   -s "NAMES"  the checks that your system can't pass, because it leaves
#               that program out: separated by commas, as the checks are
#               named in the output. They're reported "skip"
#   -l LINES    a file with texts that the boot must print, one a line: what
#               Tiny Core says before any program can look, such as "Booting
#               Core 17.1". "#" starts a comment
#   -d DIR      keep everything in DIR (boot/qemu.sh)
# From the environment: MACHINE (486), and its settings (RAM, CPU, TIMEOUT).
# RAM is 256 MB if it isn't set.

set -eu
lab=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
mkdir "$work/probe"
lines='' out=$work/out
while getopts c:f:s:l:d: option; do
	case $option in
	c) cp "$OPTARG" "$work/probe/checks.sh" ;;
	f) cp "$OPTARG" "$work/probe/" ;;
	s) echo "$OPTARG" | tr ',' '\n' | sed 's/^ *//; s/ *$//' > "$work/probe/skip.txt" ;;
	l) lines=$OPTARG ;;
	d) out=$OPTARG ;;
	*) sed -n 's/^# \(usage: .*\)/\1/p' "$0" >&2; exit 125 ;;
	esac
done
shift $((OPTIND - 1))
[ $# -eq 2 ] || { sed -n 's/^# \(usage: .*\)/\1/p' "$0" >&2; exit 125; }
[ -z "$lines" ] || [ -f "$lines" ] || { echo "core.sh: no file $lines" >&2; exit 125; }

cp "$lab/probes/core/core.guest.sh" "$work/probe/run.sh"
export RAM="${RAM:-256}"
status=0
# CONSOLE: Tiny Core's start-up messages go to serial.log, for LINES, and not
# to the screen (boot/initrd.sh).
"$lab/boot/qemu.sh" -m "${MACHINE:-486}" -a CONSOLE=/dev/ttyS0 -d "$out" "$1" "$2" "$work/probe" || status=$?
[ -n "$lines" ] || exit "$status"

echo "== what the boot printed"
# The console as text: without the colours (ESC [ numbers, a letter) and the
# carriage returns.
sed "s/$(printf '\033')\[[0-9;]*[A-Za-z]//g; s/$(printf '\r')//g" "$out/serial.log" > "$work/console"
while IFS= read -r text || [ -n "$text" ]; do
	case $text in '' | '#'*) continue ;; esac
	if grep -qF -e "$text" "$work/console"; then
		echo "ok    \"$text\""
	else
		echo "FAIL  \"$text\" isn't there"
		[ "$status" != 0 ] || status=1
	fi
done < "$lines"
exit "$status"
