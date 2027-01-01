#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Do the probes give the answers that the guide says? The ones for sound,
# NFS and Wi-Fi need more than a download: tests/sound.sh, tests/nfs.sh,
# docs/wifi.md.
#
# usage: tests/probes.sh [processors|memory|network|media|core|copy]...
#   nothing: all of them

set -u
cd "$(dirname "$0")/.." || exit 1
. tests/check.sh
tinycore/download.sh cache/tinycore || exit 1
kernel=cache/tinycore/vmlinuz initrd=cache/tinycore/core.gz
work=$(mktemp -d)
trap 'rm -rf "$log" "${work:?}"' EXIT

[ $# -gt 0 ] || set -- processors memory network media core copy
for part; do
	case $part in
	processors)
		check 0 "sse  *refused  *refused  *refused  *runs" "processors, one program at a time" probes/cpu/cpu.sh user
		check 0 "sse  *refused  *refused  *refused  *runs" "processors, in a whole PC" probes/cpu/cpu.sh $kernel $initrd ;;
	memory)
		check 0 "and not in" "the smallest RAM" probes/memory/min-ram.sh $kernel $initrd 64 80
		check 0 "ncursesw  *inodes" "inodes" env MACHINE=pentium3-128mb probes/memory/inodes.sh $kernel $initrd ncursesw
		mkdir "$work/tcz"
		: > "$work/tcz/foo.tcz"
		printf 'a\nb\n' > "$work/tcz/foo.tcz.list"
		check 0 "foo" "files of extensions" probes/memory/tcz-files.sh "$work/tcz" ;;
	network)
		check 0 "hello from the host" "a fake server" probes/network/fake-server.sh $kernel $initrd
		check 0 "guest 3 hears guest 1" "three guests" probes/network/guests.sh 3 $kernel $initrd ;;
	media)
		check 0 "the medium is /dev/sr0" "a CD" probes/boot-media/media.sh $kernel $initrd cd
		check 0 "the medium is /dev/sd" "a disk and a USB stick" probes/boot-media/media.sh $kernel $initrd disk usb ;;
	core)
		# As a repository uses it, through core.mk.
		mkdir "$work/test"
		printf 'QEMU_SYSTEM = %s\ninclude %s/core.mk\nall:\n\t@echo "the default target"\n' "$PWD/cache/tinycore" "$PWD" > "$work/Makefile"
		check 0 "the default target" "core.mk leaves the default target alone" make -C "$work"
		# shellcheck disable=SC2016 # the guest's $LAB
		echo 'check "a file came along" grep -q hi "$LAB/x"' > "$work/test/checks.sh"
		echo hi > "$work/x"
		# The kernel says the first, and Tiny Core's start-up the second.
		printf 'Linux version 6\nBooting Core\n' > "$work/test/boot-log.txt"
		check 0 'ok    "Booting Core"' "every program of core.gz, and one's own checks" make -C "$work" boot BOOT_FILES=x
		check 0 "ok    a file came along" "which are in its output" cat "$work/build/qemu-boot/output.txt"
		echo "no such line" >> "$work/test/boot-log.txt"
		check 2 'FAIL  "no such line"' "a line that the boot doesn't print" make -C "$work" boot BOOT_FILES=x ;;
	copy)
		if [ -n "$(git status --porcelain)" ]; then
			echo "skip  a copy for another repository: there are uncommitted changes"
			continue
		fi
		copy=$work/copy
		check 0 "is the lab at" "a copy for another repository" tools/export.sh "$copy"
		check 0 "TinyCoreLinux" "which boots by itself" "$copy/boot/qemu.sh" -m pentium3-128mb $kernel $initrd tests/probes/who
		echo >> "$copy/boot/qemu.sh"
		check 1 "boot/qemu.sh: FAILED" "and notices an edit" sh -c "cd '$copy' && sha256sum -c --quiet SHA256SUMS" ;;
	*) echo "probes.sh: no part $part" >&2; exit 1 ;;
	esac
done
results
