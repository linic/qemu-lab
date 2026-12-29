# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest (Tiny Core): load ALSA, wait for the card, turn it up, play
# each tone. See card.sh.
# shellcheck disable=SC1091 # a path of the guest
tce-load -i "$LAB/ext/alsa.tcz" || exit 1
# Kernels with the driver built in have no such module.
sudo modprobe snd-intel8x0 2> /dev/null

# The card's file can be there before the driver is ready to answer.
waited=0
until amixer -D hw:0 info > /dev/null 2>&1; do
	[ "$waited" -lt 30 ] || { echo "no sound card after 30 s"; cat /proc/asound/cards; exit 1; }
	sleep 1
	waited=$((waited + 1))
done
echo "== the card"
cat /proc/asound/cards /proc/asound/pcm

# Drivers start a card muted. Not every card has every control.
for control in Master PCM "Master Digital"; do
	amixer -q -D hw:0 sset "$control" 100% unmute 2> /dev/null
done

failed=0
for tone in "$LAB"/tone-*.wav; do
	rate=${tone##*-}
	echo "== playing at ${rate%.wav} samples a second"
	# hw: the card itself. "default" and "plughw" would convert a rate
	# that the card refuses, and hide it.
	aplay -q -D hw:0 "$tone" || { echo "aplay failed at ${rate%.wav}"; failed=1; }
done
exit "$failed"
