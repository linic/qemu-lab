#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest, as the first process (rdinit=/lab/first.sh): do the few
# things that a system's own start-up would have done, then run the
# probe. Written for the smallest systems: sh, mount and modprobe.

export PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin

mount -t proc proc /proc
mount -t sysfs sys /sys
# Fails on a kernel without devtmpfs, whose initramfs then brings the
# device files itself.
mount -t devtmpfs dev /dev 2> /dev/null

# Drivers for the lab's disk. A kernel with one built in has no such
# module, and that's fine.
for module in ata_piix sd_mod virtio_pci virtio_blk ext4 ext2; do
	modprobe "$module" 2> /dev/null
done

# shellcheck disable=SC1091 # a path of the guest
. /lab/run-probe.sh
