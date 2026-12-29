# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Functions for a script that runs beside the guest (boot/qemu.sh -w) and
# does what a person in front of it would: type, move the mouse, wait to
# hear something. The guest needs nothing for it, so this works with any
# system that QEMU boots.
#
#   lab=qemu-lab
#   . $lab/film/hands.sh
#   wait_for 60 console_says "== ready"
#   type_text "aplay song.wav"
#   press ret
#   wait_for 20 sound_plays
#   wait_for 300 sound_stops
#
# $lab is the lab's folder. QEMU's keyboard gives the codes of the keys, as
# a real one does: text is typed as on a US keyboard.
# shellcheck disable=SC2154 # as the header says
. "$lab/keys/keys.sh"

# monitor COMMAND: give QEMU's monitor a command. Fails once QEMU has ended:
# writing into a pipe that nobody reads would wait forever.
monitor() { [ ! -e "$LAB_RUN/stopped" ] && echo "$1" >> "$LAB_RUN/monitor.in"; }

# press KEY [MILLISECONDS]: press a key and let go: ret, esc, tab, up, f1,
# or several joined by "-": ctrl-c, shift-a. X's names work too: Return.
press() {
	name=$(qemu_key "$1") || { echo "hands.sh: $name" >&2; return 1; }
	monitor "sendkey $name ${2:-50}" || return 1
	# QEMU queues what it is told to press, and waits this long after each
	# key goes down and after each comes up. Wait as long, or whatever
	# comes next (a move of the pointer, a picture) overtakes the keys.
	sleep "$(echo "$name" | awk -F - -v ms="${2:-50}" '{ print 2 * NF * ms / 1000 }')"
}

# type_text TEXT [KEYS_A_SECOND]: type TEXT, with no Return after it, at 20
# keys a second. Shift is a key too, so "A" takes twice as long as "a". A
# guest keeps up with 40. At 80 it lost some, and Shift stayed down.
type_text() {
	held=$((500 / ${2:-20}))
	keys=$(text_keys "$1") || { echo "hands.sh: $keys" >&2; return 1; }
	for key in $keys; do press "$key" "$held" || return 1; done
}

# move_pointer RIGHT DOWN: move the mouse, in its own steps; less than 0 is
# left and up. The guest decides how far the pointer goes for one step:
# Xvesa goes two points for each, in all but the smallest moves.
# Stay under 60 at a time: Xvesa finds out what mouse it has from the first
# moves, and takes a bigger one for a sign that it guessed wrong.
move_pointer() { monitor "mouse_move $1 $2"; }

# hide_pointer: push the pointer into the bottom right corner, where only
# its tip shows. A mouse can't say where to go, but it can push until the
# edge stops it. Without a window manager, X gives the keys to the window
# under the pointer: type first, or move the pointer back over the window.
hide_pointer() {
	pushes=0
	while [ "$pushes" -lt 60 ]; do
		move_pointer 30 30 || return 1
		pushes=$((pushes + 1))
		sleep 0.02
	done
}

# chapter TITLE: start a chapter of the film here.
chapter() { echo "== $1" >> "$LAB_RUN/chapters"; }

# wait_for SECONDS COMMAND...: until COMMAND succeeds. Fails when the time
# is over, or when QEMU has ended.
wait_for() {
	left=$(($1 * 10))
	shift
	until "$@"; do
		if [ "$left" -le 0 ] || [ -e "$LAB_RUN/stopped" ]; then
			echo "hands.sh: gave up waiting for: $*" >&2
			return 1
		fi
		left=$((left - 1))
		sleep 0.1
	done
}

# What to wait for.
#
# console_says TEXT: the serial console has shown TEXT.
console_says() { grep -qF -e "$1" "$LAB_RUN/serial.log" 2> /dev/null; }
# sound_plays: the guest is playing. The sound's file grows only while the
# guest's card runs; with cables (boot/qemu.sh -c), only while something can
# be heard.
# sound_stops: it hasn't played for 5 seconds. A shorter silence can be in
# the middle of a piece: the card of a guest that is too slow runs dry, and
# stops until there is enough sound again.
# Both need a sound card: film/film.sh gives one, and boot/qemu.sh -p or
# -c.
sound_plays() {
	before=$(sound_size)
	sleep 0.3
	[ "$(sound_size)" -gt "$before" ]
}
sound_stops() {
	still=0
	while [ "$still" -lt 17 ]; do # 17 looks of 0.3 s
		if sound_plays; then return 1; fi
		still=$((still + 1))
	done
}
sound_size() { if [ -f "$LAB_OUT/audio.wav" ]; then wc -c < "$LAB_OUT/audio.wav"; else echo 0; fi; }
