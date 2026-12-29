#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Can two computers talk through their sound cards? Two guests, joined by
# cables (boot/cables.sh): guest 1 plays a tone, guest 2 records it, and the
# host measures the recording.
#
# usage: probes/sound/pair.sh KERNEL INITRD
# From the environment: MACHINE (pentium3-128mb), OUT (a folder to keep
# everything in), TCZ_DIR (a folder to take alsa.tcz from, before the
# mirrors). Needs pulseaudio and pulseaudio-utils.

set -eu
kernel=$1 initrd=$2
lab=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
out=${OUT:-$work/out}
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/probe" "$out"

# Guest 1 plays for 40 s and guest 2 listens for 20: they boot together,
# and meet somewhere in the middle.
"$lab/tinycore/extensions.sh" -b -k "$kernel" ${TCZ_DIR:+-l "$TCZ_DIR"} "$work/probe/ext" alsa
python3 "$lab/probes/sound/tones.py" make "$work/probe/tone.wav" 48000 40
echo 20 > "$work/probe/seconds"
cp "$lab/probes/sound/pair.guest.sh" "$work/probe/run.sh"
cp "$lab/extensions/guest/tcz-sound.sh" "$work/probe/"

status=0
"$lab/boot/peers.sh" 2 "$out" -c -m "${MACHINE:-pentium3-128mb}" "$kernel" "$initrd" "$work/probe" || status=$?
echo "== what guest 2 recorded"
python3 "$lab/probes/sound/tones.py" hear "$out/peer-2/artifacts/heard.wav" 440 880 5 || status=1
exit "$status"
