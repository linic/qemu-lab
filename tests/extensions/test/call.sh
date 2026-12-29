#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>

# In each of two guests whose sound cards are wired to each other: guest 1
# plays a note that guest 2 records, then the other way round
# (tests/extensions.sh).

set -u
here=$(dirname "$0")
# shellcheck source=/dev/null
. /mnt/sda/tcz-peers.sh
# shellcheck source=/dev/null
. /mnt/sda/tcz-sound.sh
tcz_sound_ready || exit 1

# call FROM NOTE: guest FROM plays NOTE, and the other one records.
call()
{
  if [ "$TCZ_PEER" = "$1" ]; then
    tcz_peers_wait "recording-$1" || exit 1
    aplay -q -D "$TCZ_SOUND" "$here/$2.wav" || exit 1
  else
    arecord -q -D "$TCZ_SOUND" -f S16_LE -r 44100 -c 1 -d 5 "$TCZ_ARTIFACTS/heard.wav" &
    recorder=$!
    # Until the card runs, what comes is lost.
    until grep -q RUNNING /proc/asound/card0/pcm0c/sub0/status; do sleep 1; done
    tcz_peers_wait "recording-$1" || exit 1
    wait "$recorder" || exit 1
  fi
  tcz_peers_wait "called-$1" || exit 1
}

echo "== guest 1 calls"
call 1 440
echo "== guest 2 calls"
call 2 660
echo "== the end"
sleep 1
