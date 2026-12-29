#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# One image that boots from a CD and, copied with dd, from a USB stick or
# a hard disk ("isohybrid"). For PCs with a BIOS; UEFI needs more.
#
# How one file can be both: a CD's data starts at its 17th sector, and the
# 32 KB before it are free. A BIOS that boots a CD looks further on, for
# the El Torito record, which names isolinux.bin. A BIOS that boots a disk
# reads the first 512 bytes: xorriso puts isohdpfx.bin there, with a
# partition table, and it finds the same isolinux.bin.
#
# usage: probes/boot-media/make-iso.sh KERNEL INITRD OUT.iso [KERNEL_WORDS]
# Needs xorriso, isolinux and syslinux-common (Debian, Ubuntu).

set -eu
kernel=$1 initrd=$2 iso=$3 words=${4:-}
stage=$(mktemp -d)
trap 'rm -rf "$stage" "$stage.log"' EXIT
chmod 755 "$stage"
mkdir -p "$stage/boot/isolinux"
cp "$kernel" "$stage/boot/vmlinuz"
cp "$initrd" "$stage/boot/initrd.gz"
cp /usr/lib/ISOLINUX/isolinux.bin /usr/lib/syslinux/modules/bios/ldlinux.c32 "$stage/boot/isolinux/"
cat > "$stage/boot/isolinux/isolinux.cfg" <<CFG
serial 0 115200
default lab
label lab
	kernel /boot/vmlinuz
	initrd /boot/initrd.gz
	append $words
CFG
# -b, -c, -no-emul-boot, -boot-load-size, -boot-info-table: the CD's side,
# as isolinux's documentation gives them. -isohybrid-mbr: the disk's side.
xorriso -as mkisofs -quiet -V QEMU_LAB -r -J \
	-b boot/isolinux/isolinux.bin -c boot/isolinux/boot.cat \
	-no-emul-boot -boot-load-size 4 -boot-info-table \
	-isohybrid-mbr /usr/lib/ISOLINUX/isohdpfx.bin \
	-o "$iso" "$stage" 2> "$stage.log" || { cat "$stage.log"; exit 1; }
