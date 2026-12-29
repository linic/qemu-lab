#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# film/hands.sh's sound_stops, without a guest: a file that grows as a
# guest's sound does, for one second, then not for two, as when the card of
# a slow guest runs dry, then for one more. sound_stops has to come after
# the second part. About ten seconds.

set -eu
cd "$(dirname "$0")/.."
lab=$PWD
LAB_RUN=$(mktemp -d)
export LAB_RUN LAB_OUT="$LAB_RUN"
writer=''
trap 'kill $writer 2> /dev/null || true; rm -rf "${LAB_RUN:?}"' EXIT
. film/hands.sh
second_of_sound() {
	for _ in 1 2 3 4 5 6 7 8 9 10; do
		echo "a tenth of a second" >> "$LAB_OUT/audio.wav"
		sleep 0.1
	done
}
{ second_of_sound; sleep 2; echo again > "$LAB_RUN/again"; second_of_sound; } &
writer=$!
wait_for 5 sound_plays
wait_for 60 sound_stops
[ -e "$LAB_RUN/again" ] || { echo "it stopped at the pause"; exit 1; }
echo "it waited for the rest"
