#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>

# In the guest: two notes, with silences around them (tests/extensions.sh).

set -u
here=$(dirname "$0")
# shellcheck source=/dev/null
. /mnt/sda/tcz-sound.sh
tcz_sound_ready || exit 1

echo "== silence"
sleep 3
echo "== note 440"
aplay -q -D hw:0 "$here/440.wav" || exit 1
echo "== silence again"
sleep 3
echo "== note 660"
aplay -q -D hw:0 "$here/660.wav" || exit 1
echo "== the end"
sleep 2
