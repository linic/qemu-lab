#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Does a kernel's sound driver really play? Boot Tiny Core with an
# emulated sound card, play tones on it, and measure the pitch of what
# came out, which QEMU writes to a WAV file.
#
# usage: probes/sound/card.sh CARD KERNEL INITRD [RATE ...]
#   CARD     ac97: an Intel AC97, in every QEMU. Its driver is
#              snd-intel8x0
#            cs4237b: the ThinkPad 560Z's Crystal chip. Needs the QEMU of
#              hardware/cs4237b/build-qemu.sh, and iasl (acpica-tools)
#   RATE     samples a second to play at (44100 and 48000 for ac97, 44100
#            for cs4237b)
# From the environment:
#   MACHINE  one of machines/ (pentium3-128mb, or 560z for cs4237b)
#   TCZ_DIR  a folder to take alsa.tcz and its dependencies from, before the
#            mirrors: a kernel's own alsa-modules, for one
#   OUT      a folder to keep the sound and the logs in

set -eu
card=$1 kernel=$2 initrd=$3
shift 3
lab=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
out=${OUT:-$work/out}
mkdir -p "$out" "$work/probe"

case $card in
ac97)
	machine=${MACHINE:-pentium3-128mb}
	[ $# -gt 0 ] || set -- 44100 48000
	device="-device AC97,audiodev=lab"
	;;
cs4237b)
	machine=${MACHINE:-560z}
	[ $# -gt 0 ] || set -- 44100
	QEMU=${QEMU:-$lab/cache/qemu-cs4237b/qemu-cs4237b}
	export QEMU
	[ -x "$QEMU" ] || { echo "card.sh: no $QEMU: run hardware/cs4237b/build-qemu.sh"; exit 125; }
	# The kernel finds the 560Z's chip through Plug and Play. QEMU has no
	# Plug and Play BIOS, but Linux also asks ACPI: this table announces
	# the chip there.
	iasl -p "$work/csc0000" "$lab/hardware/cs4237b/csc0000.asl" > /dev/null
	device="-acpitable file=$work/csc0000.aml -device cs4231a,iobase=0x534,irq=5,dma=1,audiodev=lab"
	;;
*) echo "card.sh: CARD is ac97 or cs4237b"; exit 125 ;;
esac

"$lab/tinycore/extensions.sh" -b -k "$kernel" ${TCZ_DIR:+-l "$TCZ_DIR"} "$work/probe/ext" alsa
for rate in "$@"; do python3 "$lab/probes/sound/tones.py" make "$work/probe/tone-$rate.wav" "$rate"; done
cp "$lab/probes/sound/play.guest.sh" "$work/probe/run.sh"
cp "$lab/extensions/guest/tcz-sound.sh" "$work/probe/"

status=0
CARD=$device "$lab/boot/qemu.sh" -m "$machine" -d "$out" -p \
	"$kernel" "$initrd" "$work/probe" || status=$?
# Each tone lasts 2 s: ask for 1.5 s of each. QEMU only writes while the
# card plays, so the pauses between the tones aren't in the file.
echo "== heard on the host"
python3 "$lab/probes/sound/tones.py" hear "$out/audio.wav" 440 880 "$(($# * 3 / 2))" || status=1
exit "$status"
