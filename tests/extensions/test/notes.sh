#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>

# In the guest: two notes, with silences around them (tests/extensions.sh).

set -u
here=$(dirname "$0")
waited=0
until amixer -D hw:0 info > /dev/null 2>&1; do
  [ "$waited" -lt 30 ] || { echo "no sound card after 30 s"; exit 1; }
  sleep 1
  waited=$((waited + 1))
done
for control in Master PCM; do
  amixer -q -D hw:0 sset "$control" 100% unmute || exit 1
done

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
