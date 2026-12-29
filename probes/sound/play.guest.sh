# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest (Tiny Core): load ALSA, wait for the card, turn it up, play
# each tone. See card.sh.
# shellcheck disable=SC1091 # a path of the guest
tce-load -i "$LAB/ext/alsa.tcz" || exit 1
. "$LAB/tcz-sound.sh"
tcz_sound_ready || { cat /proc/asound/cards; exit 1; }
echo "== the card"
cat /proc/asound/cards /proc/asound/pcm

failed=0
for tone in "$LAB"/tone-*.wav; do
	rate=${tone##*-}
	echo "== playing at ${rate%.wav} samples a second"
	# hw: the card itself. "default" and "plughw" would convert a rate
	# that the card refuses, and hide it.
	aplay -q -D hw:0 "$tone" || { echo "aplay failed at ${rate%.wav}"; failed=1; }
done
exit "$failed"
