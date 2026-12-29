#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Two guests whose sound cards are wired together, like two computers with
# a cable from each one's line out to the other's line in. Guest 1 plays a
# tone, guest 2 records it, and the host measures the recording.
#
# The cables are in a PulseAudio of this script's own (not the desktop's).
# A cable is a "null sink": an output that goes nowhere, whose "monitor"
# is an input that hears what goes in.
#
#   guest 1 plays into  one_to_two    records from  two_to_one.monitor
#   guest 2 plays into  two_to_one    records from  one_to_two.monitor
#
# QEMU's own "wav" output can't do this: it has no input at all, and a
# guest that records from it waits forever.
#
# usage: probes/sound/pair.sh KERNEL INITRD
# From the environment: MACHINE (pentium3-128mb), OUT (a folder to keep
# everything in), TCZ_DIR (a folder to take alsa.tcz from, before the
# mirrors). Needs pulseaudio and pulseaudio-utils.

set -eu
kernel=$1 initrd=$2
lab=$(cd "$(dirname "$0")/../.." && pwd)
for tool in pulseaudio pactl; do
	command -v "$tool" > /dev/null || { echo "pair.sh: no $tool: apt-get install pulseaudio pulseaudio-utils"; exit 125; }
done
work=$(mktemp -d)
out=${OUT:-$work/out}
mkdir -p "$work/probe" "$work/pulse" "$out"
pulse_pid=''
# shellcheck disable=SC2317,SC2329 # called by the trap
clean_up() {
	[ -z "$pulse_pid" ] || kill "$pulse_pid" 2> /dev/null || true
	rm -rf "$work"
}
trap clean_up EXIT
trap 'exit 130' INT TERM

socket=$work/pulse/native
export PULSE_RUNTIME_PATH="$work/pulse" PULSE_STATE_PATH="$work/pulse" PULSE_SERVER="unix:$socket"
# -n: none of the computer's own settings or cards. 48000: AC97's own
# rate, so the cable converts nothing.
cable='rate=48000 channels=2 format=s16le'
pulseaudio -n --daemonize=no --exit-idle-time=-1 --disallow-exit --use-pid-file=no \
	-L "module-native-protocol-unix auth-anonymous=1 socket=$socket" \
	-L "module-null-sink sink_name=one_to_two $cable" \
	-L "module-null-sink sink_name=two_to_one $cable" > "$out/pulseaudio.log" 2>&1 &
pulse_pid=$!
waited=0
until pactl info > /dev/null 2>&1; do
	waited=$((waited + 1))
	[ "$waited" -le 10 ] || { echo "pair.sh: PulseAudio didn't start"; cat "$out/pulseaudio.log"; exit 125; }
	sleep 1
done

# Guest 1 plays for 40 s and guest 2 listens for 20: they boot together,
# and meet somewhere in the middle.
"$lab/tinycore/extensions.sh" -b -k "$kernel" ${TCZ_DIR:+-l "$TCZ_DIR"} "$work/probe/ext" alsa
python3 "$lab/probes/sound/tones.py" make "$work/probe/tone.wav" 48000 40
echo 20 > "$work/probe/seconds"
cp "$lab/probes/sound/pair.guest.sh" "$work/probe/run.sh"

card() {
	echo "-audiodev pa,id=lab,server=unix:$socket,out.name=$1,in.name=$2.monitor -device AC97,audiodev=lab"
}
GUEST_OPTIONS_1=$(card one_to_two two_to_one) GUEST_OPTIONS_2=$(card two_to_one one_to_two)
export GUEST_OPTIONS_1 GUEST_OPTIONS_2
status=0
"$lab/boot/peers.sh" 2 "$out" -m "${MACHINE:-pentium3-128mb}" "$kernel" "$initrd" "$work/probe" || status=$?
echo "== what guest 2 recorded"
python3 "$lab/probes/sound/tones.py" hear "$out/peer-2/artifacts/heard.wav" 440 880 5 || status=1
exit "$status"
