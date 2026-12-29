#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>

# Functions for a test that plays or records. The test reads this file:
#
#   . /mnt/sda/tcz-sound.sh
#   tcz_sound_ready || exit 1
#   aplay -q -D "$TCZ_SOUND" /mnt/sda/test/tone.wav
#
# alsa.tcz has to be loaded: it brings the driver, amixer, aplay and
# arecord. Its own variables start with tcz_, so it doesn't change the
# test's.

# The card itself, but with any rate and any number of channels: ALSA
# converts what the card can't take. With hw:0,0, it would refuse. "default"
# needs alsa-config.tcz.
# shellcheck disable=SC2034 # for the test
TCZ_SOUND=plughw:0,0

# tcz_sound_ready [SECONDS]: wait for the card (30 seconds at most), and
# turn it up, to play and to record. Fails when there is no card, or none
# whose level can be set.
tcz_sound_ready()
{
  # Kernels with the driver built in have no such module.
  sudo modprobe snd-intel8x0 2> /dev/null
  # The card is listed before the driver is ready to answer.
  tcz_waited=0
  until amixer -D hw:0 info > /dev/null 2>&1; do
    if [ "$tcz_waited" -ge "${1:-30}" ]; then
      echo "FAILED: no sound card after $tcz_waited s. Did the guest get one, and is alsa loaded?"
      return 1
    fi
    sleep 1
    tcz_waited=$((tcz_waited + 1))
  done

  # Drivers start a card muted. 100 % is where QEMU's cards pass the sound
  # on as it is. On a real AC97, 100 % of PCM is 12 dB louder than that, and
  # a loud program would be distorted: docs/sound.md. Not every card has
  # every control.
  tcz_set=0
  for tcz_control in Master PCM "Master Digital"; do
    amixer -q -D hw:0 sset "$tcz_control" 100% unmute 2> /dev/null && tcz_set=$((tcz_set + 1))
  done
  # For recording. QEMU makes silence of anything recorded at less than
  # its own idea of full, and doesn't care which input is chosen.
  amixer -q -D hw:0 sset Capture 100% cap 2> /dev/null
  [ "$tcz_set" -gt 0 ] || { echo "FAILED: the sound card has no level to set"; return 1; }
}
