#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Run each instruction's program and say "runs" or "refused". Works in a
# guest, on a real machine, and on the host through QEMU's user mode, with
# a command to put in front:
#   sh run.sh qemu-i386 -cpu pentium2
#
# 132 is 128 + 4: signal 4, SIGILL, "illegal instruction".

cd "$(dirname "$0")" || exit 1
"$@" ./cpu-says
# shellcheck disable=SC2013 # one line of words
for name in $(cat instructions); do
	# A shell of its own, to keep its "Illegal instruction" message out.
	# shellcheck disable=SC2016 # the inner shell's
	status=$(sh -c '"$@" > /dev/null 2>&1; echo $?' sh "$@" "./$name" 2> /dev/null)
	case $status in
	0) said=runs ;;
	132) said=refused ;;
	*) said="exit $status" ;;
	esac
	printf '%-10s %s\n' "$name" "$said"
done
