#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Does boot/qemu.sh work, with each way in and each way out, and does it
# tell the truth when something goes wrong?

set -u
cd "$(dirname "$0")/.." || exit 1
. tests/check.sh
tinycore/download.sh cache/tinycore || exit 1
keep=$(mktemp -d)
trap 'rm -rf "$log" "${keep:?}"' EXIT
tinycore="cache/tinycore/vmlinuz cache/tinycore/core.gz"

# shellcheck disable=SC2086 # two words each
{
	check 0 "user: tc" "the probe runs as tc, once Tiny Core has started" \
		boot/qemu.sh -m pentium3-128mb -d "$keep" $tinycore tests/probes/who
	check 0 "^6" "a file came back from the guest" cat "$keep/artifacts/kernel.txt"
	check 0 "user: tc" "so did the output" cat "$keep/output.txt"
	check 0 "TERM=linux" "the screen's shell has the TERM of a real computer" \
		boot/qemu.sh -m pentium3-128mb $tinycore tests/probes/screen
	check 0 "user: root" "as root, with -s root" \
		boot/qemu.sh -m pentium3-128mb -s root $tinycore tests/probes/who
	check 0 "user: root" "before Tiny Core's own start-up, with -s first" \
		boot/qemu.sh -m pentium3-128mb -s first $tinycore tests/probes/who
	check 0 "user: root" "with no disk, with -o raw" \
		boot/qemu.sh -m pentium3-128mb -s first -o raw $tinycore tests/probes/who

	check 7 "about to fail" "a probe's own exit status" \
		boot/qemu.sh -m pentium3-128mb $tinycore tests/probes/fails
	check 125 "nosuchcard" "a wrong QEMU option is QEMU's failure" \
		boot/qemu.sh -m pentium3-128mb -x "-device nosuchcard" $tinycore tests/probes/who
	check 126 "Kernel panic" "a panic is a guest without an answer" \
		boot/qemu.sh -m pentium3-128mb -s first $tinycore tests/probes/panics
	check 124 "the time ran out" "a guest that hangs is stopped" \
		env TIMEOUT=20 boot/qemu.sh -m pentium3-128mb -d "$keep" $tinycore tests/probes/hangs
	check 0 "PNG image" "and its screen was saved" file "$keep/screen.png"
	check 125 "one of" "no machine named" boot/qemu.sh $tinycore tests/probes/who
	check 125 "console" "a console of your own is refused: the lab needs it" \
		boot/qemu.sh -m 486 -a console=tty1 $tinycore tests/probes/who
	# -i gives a shell on this terminal: here, a pipe that types.
	check 0 "typed: 42" "a shell, with -i" sh -c \
		"(sleep 25; echo 'echo typed: \$((6 * 7))'; sleep 2; echo 'sudo poweroff -f'; sleep 3) | timeout 60 boot/qemu.sh -m pentium3-128mb -i $tinycore"
}
results
