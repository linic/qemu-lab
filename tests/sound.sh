#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# The sound probes, with Tiny Core's own kernel and extensions, and a guest
# that hears itself. All but the first need pulseaudio and pulseaudio-utils.

set -u
cd "$(dirname "$0")/.." || exit 1
. tests/check.sh
tinycore/download.sh cache/tinycore || exit 1
kernel=cache/tinycore/vmlinuz initrd=cache/tinycore/core.gz
check 0 "right .* 880 Hz" "an AC97 plays both rates" probes/sound/card.sh ac97 $kernel $initrd
check 0 "right .* 880 Hz" "one guest hears the other" probes/sound/pair.sh $kernel $initrd

out=$(mktemp -d)
trap 'rm -rf "$log" "${out:?}"' EXIT
cp -R tests/probes/echo "$out/echo"
cp extensions/guest/tcz-sound.sh "$out/echo/"
tinycore/extensions.sh -b -k $kernel "$out/echo/ext" alsa || exit 1
probes/sound/tones.py make "$out/echo/tone.wav" 48000 3
check 0 "exit status: 0" "a guest alone, with cables, on a busy computer" boot/qemu.sh -m pentium3-128mb -c -w tests/stops.sh -d "$out/results" $kernel $initrd "$out/echo"
check 0 "right .* 880 Hz" "hears itself" probes/sound/tones.py hear "$out/results/artifacts/heard.wav" 440 880 2.5
check 0 "880 Hz: unbroken" "nothing of it lost while QEMU was stopped" probes/sound/tones.py whole "$out/results/artifacts/heard.wav" 440 880
check 0 "sound in 3.0.*peak 1[56]..." "and what it played is in audio.wav, as loud" film/heard.sh --min-seconds 2.9 "$out/results/audio.wav"
results
