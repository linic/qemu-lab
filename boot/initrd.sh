#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Add the lab's guest scripts to a core.gz, without unpacking it.
#
# core.gz is an initramfs: a cpio archive, compressed. Linux unpacks as
# many as it finds one after the other, a later file replacing an earlier
# one. So a small second archive is enough, and the first stays as it was:
# what is tested is what ships.
#
# The small archive holds:
#   /lab/run-probe.sh   finds the lab's disk, runs the probe, answers
#   /lab/settings       what run-probe.sh has to know
#   /lab/probe/         the probe itself, when the answer is "raw"
#   /opt/bootlocal.sh   what calls run-probe.sh: Tiny Core runs it at the
#                       end of its start-up. With "first", it's
#                       /lab/first.sh, which the kernel starts instead of
#                       Tiny Core's own first process
#   /etc/inittab        with "interactive": a login on the serial port
#
# usage: boot/initrd.sh [-s START] [-o ANSWER] INITRD PROBE_DIR NEW_INITRD
#        boot/initrd.sh -w START       print the kernel words it needs
# START and ANSWER are those of boot/qemu.sh, which calls this; START can
# also be "interactive".

set -eu
lab=$(cd "$(dirname "$0")/.." && pwd)
start=tc answer=disk words_only=no
while getopts s:o:w: option; do
	case $option in
	s) start=$OPTARG ;;
	o) answer=$OPTARG ;;
	w) start=$OPTARG words_only=yes ;;
	*) exit 125 ;;
	esac
done
shift $((OPTIND - 1))

# norestore: don't look for saved settings; noswap: nor for swap, on what
# is a test's disk.
# CONSOLE: the kernel leaves this word to busybox's init, which then has the
# screen for its console, as on a computer with no serial one. Otherwise it
# would find the serial port at /dev/console, and say TERM=vt102 to every
# program, those on the screen too. Tiny Core's start-up messages also go
# there. "interactive" is a shell on the serial port: it does without.
case $start in
interactive) user=tc words='norestore noswap' ;;
tc) user=tc words='norestore noswap CONSOLE=/dev/tty0' ;;
root) user=root words='norestore noswap CONSOLE=/dev/tty0' ;;
first) user=root words='rdinit=/lab/first.sh' ;;
*) echo "initrd.sh: START is tc, root or first, not $start" >&2; exit 125 ;;
esac
if [ "$words_only" = yes ]; then
	# console=: the kernel prints on the screen and on the serial port, the
	# last one being /dev/console. panic=-1: after a panic, restart at once,
	# which QEMU's -no-reboot turns into its end.
	echo "console=tty0 console=ttyS0 panic=-1 $words"
	exit 0
fi

initrd=$1 probe=$2 new=$3
overlay=$(mktemp -d)
trap 'rm -rf "$overlay" "$overlay.gz"' EXIT
chmod 755 "$overlay"
mkdir "$overlay/lab"
cp "$lab/boot/guest/run-probe.sh" "$lab/boot/guest/net.sh" "$overlay/lab/"
if [ "$start" = first ]; then
	cp "$lab/boot/guest/first.sh" "$overlay/lab/first.sh"
	chmod 755 "$overlay/lab/first.sh"
else
	mkdir "$overlay/opt"
	cp "$lab/boot/guest/bootlocal.sh" "$overlay/opt/bootlocal.sh"
	chmod 755 "$overlay/opt/bootlocal.sh"
fi
if [ "$start" = interactive ]; then
	mkdir "$overlay/etc"
	cp "$lab/boot/guest/inittab-serial" "$overlay/etc/inittab"
fi
# LAB_ASK: the port where boot/requests.sh listens, COM2 in Linux's words.
cat > "$overlay/lab/settings" <<SETTINGS
ANSWER=$answer
RUN_AS=$user
LAB_INTERACTIVE=$([ "$start" != interactive ] || echo yes)
LAB_ASK=$([ "$start" = interactive ] || echo /dev/ttyS1)
LAB_NETWORK=${LAB_NETWORK:-none}
LAB_PEER=${LAB_PEER:-}
LAB_PEERS=${LAB_PEERS:-}
LAB_CARD=${LAB_CARD:-}
LAB_SCREEN=${LAB_SCREEN:-}
SETTINGS
chmod 644 "$overlay/lab/settings"
if [ "$answer" = raw ]; then
	cp -R "$probe" "$overlay/lab/probe"
	chmod -R a+rX "$overlay/lab/probe"
fi
# Files only, and the lab's own folder: a folder that core.gz has too
# (/opt, /etc) would get this archive's owner and mode.
(cd "$overlay" && { echo lab && find lab -mindepth 1 && find ./* -type f ! -path './lab/*' | sed 's|^\./||'; } |
	cpio -o -H newc -R 0:0 --quiet | gzip) > "$overlay.gz"
cat "$initrd" "$overlay.gz" > "$new"
