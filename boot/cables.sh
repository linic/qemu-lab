# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Functions for boot/qemu.sh and boot/peers.sh: sound cards joined by
# cables, so that a guest can also record (boot/qemu.sh -c).
#
# QEMU's "wav" output has no input at all: a guest that records from it
# waits forever, or gets an error. Its "pa" one has both, and speaks to a
# PulseAudio. This starts one for the test alone, which knows nothing of
# this computer's own sound cards or desktop.
#
# A cable is a "null sink": an output that goes nowhere, with a "monitor", an
# input that hears whatever goes in. Each guest plays into one of its own:
#
#   one guest    plays into guest_1    records from guest_1.monitor: itself
#   two guests   guest 1 plays into guest_1, and records from guest_2.monitor
#                guest 2 the other way round. No guest hears itself
#
# Needs pulseaudio, pactl and parec (pulseaudio-utils), and python3.

# cables_start COUNT DIR: start a PulseAudio with COUNT cables, whose files
# go in DIR. Sets cables_pid, for who has to stop it, and LAB_CABLES, for
# who has to find it. Says why, and fails, if it can't.
cables_start() {
	for tool in pulseaudio pactl parec python3; do
		command -v "$tool" > /dev/null || { echo "cables.sh: no $tool: apt-get install pulseaudio pulseaudio-utils python3" >&2; return 1; }
	done
	mkdir -p "$2/pulse"
	LAB_CABLES=$2/pulse/native
	export LAB_CABLES PULSE_RUNTIME_PATH="$2/pulse" PULSE_STATE_PATH="$2/pulse" PULSE_SERVER="unix:$LAB_CABLES"
	cables_log=$2/pulse/log.txt
	# 48000 is AC97's own rate, so that nothing has to be converted.
	cables_count=$1
	set --
	while [ "$cables_count" -gt 0 ]; do
		set -- -L "module-null-sink sink_name=guest_$cables_count rate=48000 channels=2 format=s16le" "$@"
		cables_count=$((cables_count - 1))
	done
	# -n: none of this computer's settings or cards. auth-anonymous: no
	# secret file to look for.
	pulseaudio -n --daemonize=no --exit-idle-time=-1 --disallow-exit --use-pid-file=no \
		-L "module-native-protocol-unix auth-anonymous=1 socket=$LAB_CABLES" "$@" > "$cables_log" 2>&1 &
	cables_pid=$!
	cables_waited=0
	until pactl info > /dev/null 2>&1; do
		cables_waited=$((cables_waited + 1))
		if [ "$cables_waited" -gt 50 ] || ! kill -0 "$cables_pid" 2> /dev/null; then
			echo "cables.sh: PulseAudio didn't start:" >&2
			cat "$cables_log" >&2
			return 1
		fi
		sleep 0.2
	done
}

# cables_audio N FROM: QEMU's option for guest N, which hears guest FROM.
# A card (-device ...,audiodev=lab) goes with it.
#
# latency and buffer-length, in microseconds: how much sound can wait in the
# cable, and in QEMU. This computer stops QEMU for a moment when it has much
# to do, and on a slow one QEMU is often late. The sound goes on meanwhile:
#
#   out: the guest plays nothing for that moment. With little sound waiting,
#        the cable runs dry: a hole.
#   in:  the guest takes nothing from the cable. With little room to wait
#        in, the cable throws sound away: a piece is missing from what the
#        guest records, though audio.wav has it.
#
# With QEMU's own values, a stop of 0.06 s breaks the sound on either side;
# with these, one of 0.12 s doesn't (tests/sound.sh). The cost: a guest
# hears the other 0.1 to 0.2 s later.
cables_audio() {
	cables_waiting=150000
	echo "pa,id=lab,server=unix:$LAB_CABLES,in.name=guest_$2.monitor,out.name=guest_$1,out.latency=$cables_waiting,out.buffer-length=$cables_waiting,in.latency=$cables_waiting,in.buffer-length=$cables_waiting"
}
