#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: 2026 linic <linic@hotmail.ca>
#
# Can Tiny Core keep its extensions on an NFS server, as a computer
# without a disk would? Boot it with its tce directory on a share of this
# computer, once for each NFS version, and check from both sides.
#
# Each boot gets a new folder in SHARE, tinycore-DATE-nfsN/, with a file for
# the guest to read and a tce directory with one small extension. It's
# removed when the boot passed, and kept otherwise; nothing else in SHARE is
# touched. The name is new each time because a server that remembers what it
# served (NFS-Ganesha does) goes on showing a folder that was removed and
# made again behind its back.
#
# The guest does all of it with Tiny Core's own boot codes:
#   nfsmount=SERVER:EXPORT[:vers=4] tce=nfs/NAME/tce
#
# usage: probes/nfs/nfs.sh KERNEL INITRD SHARE [SERVER:EXPORT]
#   SHARE          the folder that an NFS server on this computer shares,
#                  writable by you (docs/network.md says how to set one up)
#   SERVER:EXPORT  how the guest finds it: 10.0.2.2, which is this computer,
#                  and SHARE's own path, unless said otherwise
# From the environment:
#   NFS_VERSIONS   "3" by default: nfsmount= with no option, which Tiny Core
#                  mounts with nolock. "4" needs a mount that knows NFSv4,
#                  and the BusyBox of the official 17.1 has none. "3o" is
#                  version 3 with an option given (vers=3), which
#                  makes 17.1 drop nolock, and the mount fail
#   OVERLAY        a folder whose files replace core.gz's: a start-up script
#                  you changed, say. They go in folders that core.gz has
#   MACHINE (486), RAM (256), and the machine's other settings
# Needs mksquashfs (squashfs-tools), and an NFS server.

set -eu
lab=$(cd "$(dirname "$0")/../.." && pwd)
[ $# -eq 3 ] || [ $# -eq 4 ] || { sed -n 's/^# \(usage: .*\)/\1/p' "$0" >&2; exit 125; }
kernel=$1 initrd=$2 share=$3 remote=${4:-10.0.2.2:$3}
command -v mksquashfs > /dev/null || { echo "nfs.sh: no mksquashfs: apt-get install squashfs-tools" >&2; exit 125; }
if [ ! -d "$share" ] || [ ! -w "$share" ]; then echo "nfs.sh: $share isn't a folder that $(id -un) can write in" >&2; exit 125; fi
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

if [ -n "${OVERLAY:-}" ]; then
	# Files only: a folder in this archive would change the owner and the
	# mode of core.gz's.
	(cd "$OVERLAY" && find . -type f | cpio -o -H newc -R 0:0 --quiet | gzip) > "$work/overlay.gz"
	cat "$initrd" "$work/overlay.gz" > "$work/initrd.gz"
	initrd=$work/initrd.gz
fi
mkdir -p "$work/extension/usr/local/bin"
printf '#!/bin/sh\necho "loaded from the NFS share"\n' > "$work/extension/usr/local/bin/lab-nfs"
chmod 755 "$work/extension/usr/local/bin/lab-nfs"

export RAM="${RAM:-256}"
date=$(date -u +%Y%m%d%H%M%S) failed=0
for version in ${NFS_VERSIONS:-3}; do
	name=tinycore-$date-nfs$version
	case $version in
	3) code="nfsmount=$remote" ;;
	3o) code="nfsmount=$remote:vers=3" ;;
	4) code="nfsmount=$remote:vers=4" ;;
	*) echo "nfs.sh: NFS_VERSIONS has 3, 3o or 4, not $version" >&2; exit 125 ;;
	esac
	folder=$share/$name
	mkdir -p "$folder/tce/optional"
	echo "written by the host for NFSv$version" > "$folder/from-host.txt"
	mksquashfs "$work/extension" "$folder/tce/optional/lab-nfs.tcz" -noappend -all-root -quiet -no-progress > /dev/null
	(cd "$folder/tce/optional" && md5sum lab-nfs.tcz > lab-nfs.tcz.md5.txt)
	echo lab-nfs.tcz > "$folder/tce/onboot.lst"
	# The guest writes as tc and as root, whom the server may take for
	# nobody.
	chmod -R a+rwX "$folder"

	mkdir -p "$work/probe"
	cp "$lab/probes/nfs/nfs.guest.sh" "$work/probe/run.sh"
	printf 'vers=%s\nname=%s\n' "${version%o}" "$name" > "$work/probe/names"
	status=0
	# CONSOLE: what Tiny Core says of the mount goes to serial.log, and not
	# to the screen (boot/initrd.sh).
	"$lab/boot/qemu.sh" -m "${MACHINE:-486}" -s root -n dhcp -d "$work/out" \
		-a "$code tce=nfs/$name/tce CONSOLE=/dev/ttyS0" \
		"$kernel" "$initrd" "$work/probe" || status=$?
	if grep -qs "NFSv${version%o}" "$folder/from-guest.txt" && grep -qs "NFSv${version%o}" "$folder/tce/from-tc.txt"; then
		echo "ok    the host sees both files that the guest wrote"
	else
		echo "FAIL  the host doesn't see the files that the guest wrote"
		# Tiny Core only says "failed" on its console. What it said:
		grep -a -E 'Mounting|bb-mount|nfs:|NFS:|failed' "$work/out/serial.log" | head -n 8
		status=1
	fi
	if [ "$status" = 0 ]; then
		rm -rf "${folder:?}"
	else
		echo "nfs.sh: NFSv$version failed; its folder is kept: $folder"
		failed=1
	fi
done
exit "$failed"
