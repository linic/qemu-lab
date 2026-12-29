#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Several guests on one network: does each one hear all the others? The
# start of any test between machines (a server and its clients, a game).
#
# usage: probes/network/guests.sh COUNT KERNEL INITRD
# From the environment: MACHINE (pentium3-128mb), NET_CARD (the machine's).

set -eu
count=$1 kernel=$2 initrd=$3
lab=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/probe"
cp "$lab/probes/network/guests.guest.sh" "$work/probe/run.sh"
"$lab/boot/peers.sh" "$count" "$work/out" -m "${MACHINE:-pentium3-128mb}" -s first -o raw \
	"$kernel" "$initrd" "$work/probe"
