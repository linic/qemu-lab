# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In each of the two guests: guest 1 plays, guest 2 records, both twice as
# long as needed since neither can see when the other is ready. See pair.sh.
# shellcheck disable=SC1091 # a path of the guest
tce-load -i "$LAB/ext/alsa.tcz" || exit 1
sudo modprobe snd-intel8x0 2> /dev/null
until amixer -D hw:0 info > /dev/null 2>&1; do sleep 1; done
for control in Master PCM; do amixer -q -D hw:0 sset "$control" 100% unmute; done
# QEMU takes the capture level for a volume, and its "0 dB" for silence:
# it has to be 100%. It ignores which input (Mic, Line) is chosen.
amixer -q -D hw:0 sset Capture 100% cap

if [ "$LAB_PEER" = 1 ]; then
	echo "guest 1 plays"
	aplay -q -D plughw:0,0 "$LAB/tone.wav"
else
	echo "guest 2 records"
	arecord -q -D plughw:0,0 -f S16_LE -r 48000 -c 2 -d "$(cat "$LAB/seconds")" "$LAB_ARTIFACTS/heard.wav"
fi
