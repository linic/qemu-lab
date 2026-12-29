# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In a guest that hears itself (boot/qemu.sh -c): play a tone, and record it
# at the same time. tests/sound.sh.
# shellcheck disable=SC1091 # a path of the guest
tce-load -i "$LAB/ext/alsa.tcz" || exit 1
. "$LAB/tcz-sound.sh"
tcz_sound_ready || exit 1
arecord -q -D "$TCZ_SOUND" -f S16_LE -r 48000 -c 2 -d 6 "$LAB_ARTIFACTS/heard.wav" &
recorder=$!
sleep 1
aplay -q -D "$TCZ_SOUND" "$LAB/tone.wav" || exit 1
wait "$recorder"
