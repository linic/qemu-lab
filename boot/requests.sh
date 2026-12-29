#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Beside each guest, on the host: do what the guest asks. A program in the
# guest can't press the keys of its own keyboard, take a picture of its own
# screen once it hangs, or know that another guest is ready. This side can.
#
# boot/qemu.sh gives the guest a second serial port (COM2, /dev/ttyS1), on
# a pair of named pipes, and starts this script. The guest writes a line
# there and waits for the answer: "ok", or "error: WHY".
# extensions/guest/tcz-keys.sh and tcz-peers.sh are its side.
#
#   key NAME[:HOLD]  press a key, or several joined by "-" (ctrl-alt-f2), for
#                    HOLD milliseconds (100), then let go. NAME is QEMU's or
#                    X's: keys/keys.sh
#   text TEXT        type TEXT, as on a US keyboard
#   screendump NAME  a picture of the screen, as the graphics card shows it,
#                    in the results' artifacts/NAME.png
#   peers-wait NAME  answer once every guest has asked for the same NAME: a
#                    meeting point. An error if one of them ends before
#
# The keys go through QMP, QEMU's monitor for programs: a command and an
# answer are a line of JSON each, so a key that QEMU doesn't know is an
# error that can be told to the guest. The other monitor, for people, types
# as well, but its answers are hard to read for a script.
#
# From boot/qemu.sh: LAB_RUN, the folder with the pipes; LAB_OUT, where the
# results go; LAB_PEER, LAB_PEERS and LAB_MEET for several guests.

set -u
lab=$(cd "$(dirname "$0")/.." && pwd)
. "$lab/keys/keys.sh"

# Every pipe is opened to read and to write, even if one is enough: opening
# a pipe for one alone waits until somebody opens its other end.
exec 3<> "$LAB_RUN/monitor.in" 5<> "$LAB_RUN/ask.out" 6<> "$LAB_RUN/ask.in" \
	7<> "$LAB_RUN/qmp.in" 8<> "$LAB_RUN/qmp.out"

# qmp COMMAND: give QMP a command and wait for its answer: {"return": ...},
# or {"error": ...}, whose description is printed. Lines with "event" come
# in between, when the guest restarts or stops.
qmp() {
	echo "$1" >&7
	while IFS= read -r line <&8; do
		case $line in
		'{"return"'*) return 0 ;;
		'{"error"'*)
			echo "$line" | sed -n 's/.*"desc": *"\(.*\)"[^"]*$/\1/p'
			return 1
			;;
		esac
	done
}

# press NAME HOLD: one key, or several together, down and up again.
press() {
	key=$(qemu_key "$1") || { echo "error: $key"; return 1; }
	codes=$(echo "$key" | sed 's/[^-]*/{"type": "qcode", "data": "&"}/g; s/-/, /g')
	if ! why=$(qmp "{\"execute\": \"send-key\", \"arguments\": {\"keys\": [$codes], \"hold-time\": $2}}"); then
		echo "error: QEMU didn't type '$1': $why"
		return 1
	fi
	# QEMU answers at once, with the key still down. The pause after it is
	# for programs that look at the keyboard a few times a second.
	sleep "$(awk -v ms="$2" 'BEGIN { print (ms + 100) / 1000 }')"
}

# file_name NAME: is it a plain name, that can't lead out of the folder?
file_name() {
	case $1 in
	'' | .* | *[!A-Za-z0-9._-]*) echo "error: '$1' isn't a name of letters, digits, '.', '_' and '-'"; return 1 ;;
	esac
}

picture() {
	file_name "$1" || return
	file=$LAB_OUT/artifacts/$1.png
	rm -f "$file"
	echo "screendump $file -f png" >&3
	tries=0
	# A PNG ends with "IEND" and 4 bytes more: then it's whole.
	until [ -s "$file" ] && [ "$(tail -c 8 "$file" | head -c 4)" = IEND ]; do
		[ "$tries" -lt 100 ] || { echo "error: QEMU wrote no $1.png in 10 s"; return; }
		tries=$((tries + 1))
		sleep 0.1
	done
	echo ok
}

meet() {
	file_name "$1" || return
	[ -n "${LAB_MEET:-}" ] || { echo "error: this guest is alone: boot/peers.sh boots several"; return; }
	# shellcheck disable=SC2153 # boot/peers.sh sets both
	: > "$LAB_MEET/at.$1.$LAB_PEER"
	while :; do
		here=0 other=1
		while [ "$other" -le "$LAB_PEERS" ]; do
			if [ -e "$LAB_MEET/at.$1.$other" ]; then
				here=$((here + 1))
			elif [ -e "$LAB_MEET/ended.$other" ]; then
				echo "error: guest $other ended before reaching '$1'"
				return
			fi
			other=$((other + 1))
		done
		[ "$here" -lt "$LAB_PEERS" ] || break
		sleep 0.5
	done
	echo ok
}

answer() {
	what=${1%% *} rest=''
	case $1 in *' '*) rest=${1#* } ;; esac
	case $what in
	key)
		hold=100
		case $rest in *:*) hold=${rest##*:} ;; esac
		case $hold in '' | *[!0-9]*) echo "error: '$hold' isn't a number of milliseconds"; return ;; esac
		press "${rest%%:*}" "$hold" && echo ok
		;;
	text)
		keys=$(text_keys "$rest") || { echo "error: $keys"; return; }
		for name in $keys; do press "$name" 100 || return; done
		echo ok
		;;
	screendump) picture "$rest" ;;
	peers-wait) meet "$rest" ;;
	*) echo "error: '$what' isn't key, text, screendump or peers-wait" ;;
	esac
}

# QMP greets, then waits to be told which of its extras to use: none.
IFS= read -r _ <&8
qmp '{"execute": "qmp_capabilities"}'
while IFS= read -r request <&5; do
	answer "$(printf "%s" "$request" | tr -d "\r")" >&6
done
