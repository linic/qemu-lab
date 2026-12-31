#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Film a guest, with its sound: boot it as boot/qemu.sh does, with a sound
# card, and make an MP4 of what it showed and played.
#
# usage: film/film.sh FILM.mp4 QEMU_SH_ARGUMENTS...
#   film/film.sh film.mp4 -m pentium3-128mb KERNEL INITRD PROBE
#
# Things to do beside the guest go in a script, with -w: see film/hands.sh.
#
# From the environment:
#   FPS     pictures a second, in the recording and in the film (12)
#   FROM    where the film starts and stops: seconds from QEMU's first
#   TO      picture, or a part of a chapter's title. Chapters are the lines
#           "== TITLE" on the serial console, and hands.sh's "chapter"
#   CROP    WIDTHxHEIGHT: only the middle of the screen; WIDTHxHEIGHT+X+Y:
#           only that part
#   CODEC   how the film is compressed: h264, or mpeg4 for a player on an
#           old computer (docs/film.md)
#   SOUNDS  how many sounds, with silence between them, there should be: a
#           guest that is too slow cuts one sound in pieces. For one guest
#   CARD    QEMU's options for another sound card (boot/qemu.sh -p)
#   PEERS   film this many guests on one network, side by side:
#           boot/peers.sh. They have a sound card, and the film their sound,
#           if QEMU_SH_ARGUMENTS has -p, or -c, which wires two of them to
#           each other
#   KEEP    a folder for the guest's results, the recording with them:
#           film/join.py can then make another film from it, with other
#           limits, and no boot
#
# Exit status: boot/qemu.sh's, or 1 if the film couldn't be made. The film
# is made even when the probe fails: that's when one wants to see it.
#
# Needs python3 and ffmpeg.

set -eu
[ $# -ge 3 ] || { sed -n 's/^# \(usage: .*\)/\1/p' "$0" >&2; exit 125; }
for tool in python3 ffmpeg; do command -v "$tool" > /dev/null || { echo "film.sh: no $tool: apt-get install $tool" >&2; exit 125; }; done
lab=$(cd "$(dirname "$0")/.." && pwd)
film=$1
shift
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
trap 'exit 130' INT TERM

export FPS="${FPS:-12}"
results=${KEEP:-$work}
recorder="exec '$lab/film/record.py'"
status=0
if [ -n "${PEERS:-}" ]; then
	"$lab/boot/peers.sh" "$PEERS" "$results" -w "$recorder" "$@" || status=$?
	set --
	while [ $# -lt "$PEERS" ]; do set -- "$@" "$results/peer-$(($# + 1))"; done
else
	"$lab/boot/qemu.sh" -d "$results" -p -w "$recorder" "$@" || status=$?
	set -- "$results"
fi
[ -s "$1/film/frames.txt" ] || { echo "film.sh: nothing was recorded" >&2; exit "$((status ? status : 1))"; }
set -- "$@" "$film"
[ -z "${FROM:-}" ] || set -- --from "$FROM" "$@"
[ -z "${TO:-}" ] || set -- --to "$TO" "$@"
[ -z "${CROP:-}" ] || set -- --crop "$CROP" "$@"
[ -z "${CODEC:-}" ] || set -- --codec "$CODEC" "$@"
[ -z "${SOUNDS:-}" ] || set -- --sounds "$SOUNDS" "$@"
"$lab/film/join.py" "$@" || exit "$((status ? status : 1))"
exit "$status"
