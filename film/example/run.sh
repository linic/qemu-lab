# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest (Tiny Core, as the user tc): three notes with silences
# between them, and the screen turning white for as long as each one
# plays. film/example.sh films it. The answer says when each note began,
# on the guest's own clock.
# shellcheck disable=SC1091 # a path of the guest
tce-load -i "$LAB/ext/alsa.tcz" || exit 1
sudo modprobe snd-intel8x0 2> /dev/null
waited=0
until amixer -D hw:0 info > /dev/null 2>&1; do
	[ "$waited" -lt 30 ] || { echo "no sound card after 30 s"; exit 1; }
	sleep 1
	waited=$((waited + 1))
done
for control in Master PCM; do amixer -q -D hw:0 sset "$control" 100% unmute; done

# The card's own word on whether it plays. A kernel built without
# CONFIG_SND_VERBOSE_PROCFS (tcl-core-560z's) has no such file: there, a
# note counts as begun when aplay is started.
status=/proc/asound/card0/pcm0p/sub0/status
playing() { [ ! -e $status ] || grep -q RUNNING $status; }
# Straight to the screen: what a probe prints goes to the lab's disk.
screen() { printf '%b' "$1" | sudo tee /dev/tty1 > /dev/null; }

for note in "$LAB"/note-*.wav; do
	name=${note##*/note-}
	screen "\033[0m\033[2J\033[H\n  ${name%.wav}: a silence first\n"
	echo "== note ${name%.wav}" | sudo tee /dev/console > /dev/null
	sleep 2
	aplay -q -D hw:0 "$note" &
	player=$!
	until playing; do kill -0 "$player" 2> /dev/null || break; done
	echo "note ${name%.wav} began at $(cut -d ' ' -f 1 /proc/uptime)"
	screen "\033[30;47m\033[2J\033[H\n  ${name%.wav}\n"
	wait "$player" || exit 1
done
screen "\033[0m\033[2J"
echo "== the end" | sudo tee /dev/console > /dev/null
sleep 1
