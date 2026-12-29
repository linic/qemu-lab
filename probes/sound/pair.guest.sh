# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In each of the two guests: guest 1 plays, guest 2 records, both twice as
# long as needed since neither can see when the other is ready. See pair.sh.
# shellcheck disable=SC1091 # a path of the guest
tce-load -i "$LAB/ext/alsa.tcz" || exit 1
. "$LAB/tcz-sound.sh"
tcz_sound_ready || exit 1

if [ "$LAB_PEER" = 1 ]; then
	echo "guest 1 plays"
	aplay -q -D "$TCZ_SOUND" "$LAB/tone.wav"
else
	echo "guest 2 records"
	arecord -q -D "$TCZ_SOUND" -f S16_LE -r 48000 -c 2 -d "$(cat "$LAB/seconds")" "$LAB_ARTIFACTS/heard.wav"
fi
