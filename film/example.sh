#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# An example: film a Tiny Core guest that plays three notes, with silences
# between them, and turns its screen white while each one plays. Picture
# and sound should change together all along.
#
# usage: film/example.sh FILM.mp4 KERNEL INITRD
# From the environment: MACHINE (pentium3-128mb), TCZ_DIR (a folder to take
# alsa.tcz and its dependencies from, before the mirrors), and
# film/film.sh's own.

set -eu
[ $# -eq 3 ] || { sed -n 's/^# \(usage: .*\)/\1/p' "$0" >&2; exit 125; }
film=$1 kernel=$2 initrd=$3
lab=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/probe"
cp "$lab/film/example/run.sh" "$lab/extensions/guest/tcz-sound.sh" "$work/probe/"
"$lab/tinycore/extensions.sh" -b -k "$kernel" ${TCZ_DIR:+-l "$TCZ_DIR"} "$work/probe/ext" alsa
# Two sample rates: QEMU turns both into the 44,100 of its file.
python3 "$lab/probes/sound/tones.py" make "$work/probe/note-1.wav" 44100 1.5
python3 "$lab/probes/sound/tones.py" make "$work/probe/note-2.wav" 22050 3
python3 "$lab/probes/sound/tones.py" make "$work/probe/note-3.wav" 48000 1
export FROM="${FROM:-note 1}" TO="${TO:-the end}"
"$lab/film/film.sh" "$film" -m "${MACHINE:-pentium3-128mb}" "$kernel" "$initrd" "$work/probe"
