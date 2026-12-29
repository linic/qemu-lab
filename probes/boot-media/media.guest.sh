# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest: the boot worked, since this runs. Can the system also read
# the medium it came from? A BIOS reads it for the boot loader; afterwards
# Linux needs its own driver, and a USB stick takes a few seconds to show
# up. See media.sh.
for module in isofs sr_mod usb-storage ehci-pci; do modprobe "$module" 2> /dev/null; done
mkdir -p /mnt/medium
waited=0
while [ "$waited" -lt 30 ]; do
	while read -r _ _ _ name; do
		case $name in
		sr0 | sd[a-z])
			if mount -t iso9660 -o ro "/dev/$name" /mnt/medium 2> /dev/null; then
				if [ -f /mnt/medium/boot/isolinux/isolinux.cfg ]; then
					echo "booted, and the medium is /dev/$name after $waited s"
					exit 0
				fi
				umount /mnt/medium
			fi
			;;
		esac
	done < /proc/partitions
	sleep 1
	waited=$((waited + 1))
done
echo "booted, but no disk here holds the image:"
cat /proc/partitions
exit 1
