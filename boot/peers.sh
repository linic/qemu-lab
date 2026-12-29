#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Boot several guests at once, on one emulated Ethernet, each with the
# same probe. Guest N has $LAB_PEER = N and the address 10.0.50.N.
#
# The network is QEMU's socket network: every card sends its frames to a
# UDP multicast group and hears everybody's, like computers on a hub. It
# needs no root and no bridge, and nothing leaves this computer. The group
# is picked at random, so that two runs at once don't hear each other.
#
# usage: boot/peers.sh COUNT OUT_DIR BOOT_QEMU_ARGUMENTS...
#   Everything after OUT_DIR goes to boot/qemu.sh as it is, except -n and
#   -d, which this script gives. Each guest's results are in
#   OUT_DIR/peer-N/ (boot/qemu.sh -d says what), with all that it printed in
#   log.txt.
# From the environment: GUEST_OPTIONS_1, GUEST_OPTIONS_2...: more QEMU
# options for that guest alone (another disk, a card that only it has).
#
# With -c among the arguments, the sound cards of two guests are wired to
# each other: what one plays, the other can record (boot/cables.sh).
#
# A probe can wait for the others: extensions/guest/tcz-peers.sh. The
# meeting points are files in a folder that the guests' boot/requests.sh
# share.
#
# Exits with 0 when every guest did, else with the first failure's status.

set -eu
lab=$(cd "$(dirname "$0")/.." && pwd)
count=$1 out=$2
shift 2
case $count in
'' | *[!0-9]* | 0 | 1) echo "peers.sh: COUNT is a number of guests, 2 or more, not \"$count\"" >&2; exit 125 ;;
esac

# od reads two bytes of /dev/urandom as a number from 0 to 65535.
random() { od -A n -t u2 -N 2 /dev/urandom | tr -d ' '; }
group=239.255.$(($(random) % 256)).$(($(random) % 254 + 1)):$(($(random) % 40000 + 20000))

wired=no
for argument; do [ "$argument" != -c ] || wired=yes; done
if [ "$wired" = yes ] && [ "$count" != 2 ]; then
	echo "peers.sh: -c wires two guests' sound cards to each other, not $count" >&2
	exit 125
fi

LAB_MEET=$(mktemp -d) LAB_PEERS=$count
export LAB_MEET LAB_PEERS
pids='' cables_pid=''
# shellcheck disable=SC2086 # one argument for each process
trap 'kill $pids 2> /dev/null; exit 130' INT TERM
trap '[ -z "$cables_pid" ] || kill "$cables_pid" 2> /dev/null; rm -rf "${LAB_MEET:?}"' EXIT
if [ "$wired" = yes ]; then
	. "$lab/boot/cables.sh"
	cables_start 2 "$LAB_MEET" || exit 125
fi
echo "peers.sh: $count guests on $group; to follow one: tail -f $out/peer-1/serial.log"

peer=1
while [ "$peer" -le "$count" ]; do
	mkdir -p "$out/peer-$peer"
	eval "options=\${GUEST_OPTIONS_$peer:-}"
	# shellcheck disable=SC2154 # set by the eval
	"$lab/boot/qemu.sh" -n "peer:$peer:$group" -d "$out/peer-$peer" -x "$options" "$@" \
		> "$out/peer-$peer/log.txt" 2>&1 &
	pids="$pids $!"
	peer=$((peer + 1))
done

peer=1 failure=0
for pid in $pids; do
	status=0
	wait "$pid" || status=$?
	[ "$failure" != 0 ] || failure=$status
	echo "== guest $peer of $count: exit status $status"
	cat "$out/peer-$peer/log.txt"
	peer=$((peer + 1))
done
exit "$failure"
