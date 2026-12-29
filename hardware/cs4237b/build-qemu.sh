#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Build a QEMU 8.2.2 whose cs4231a sound card answers like a Crystal
# CS4237B, and nothing else that isn't needed (no KVM, no windows, one
# architecture). Takes a few minutes. Your installed QEMU isn't touched:
# everything goes in DIR, and DIR/qemu-cs4237b starts it.
#
# The source is Ubuntu's copy of the release, which leaves out the
# firmware (SeaBIOS, the VGA BIOS): the installed QEMU's packages have
# it, and qemu-cs4237b says where.
#
# On Debian or Ubuntu, first:
#   apt-get install build-essential libglib2.0-dev libpixman-1-dev libpng-dev meson \
#     ninja-build python3-venv pkg-config zlib1g-dev flex bison \
#     qemu-system-x86 seabios
#
# usage: hardware/cs4237b/build-qemu.sh [DIR]   (default cache/qemu-cs4237b)

set -eu
here=$(cd "$(dirname "$0")" && pwd)
lab=$(cd "$here/../.." && pwd)
dir=${1:-$lab/cache/qemu-cs4237b}
mkdir -p "$dir"
dir=$(cd "$dir" && pwd)
"$lab/tools/fetch.sh" "$dir/qemu.tar.xz" 5e692dd20950a819ff6550cd3974e00319a93f47c0a15f808c58df1a9e4d2478 \
	"https://archive.ubuntu.com/ubuntu/pool/main/q/qemu/qemu_8.2.2+ds.orig.tar.xz"

rm -rf "$dir/source"
mkdir "$dir/source"
tar -xf "$dir/qemu.tar.xz" -C "$dir/source" --strip-components=1
cd "$dir/source"
patch -p1 < "$here/qemu-8.2.2-cs4237b.patch"
# This copy has no UEFI firmware to unpack, so skip that step.
sed -i 's/^if unpack_edk2_blobs/if false/' pc-bios/meson.build
mkdir build
cd build
../configure --target-list=i386-softmmu --without-default-features \
	--enable-tcg --enable-pixman --enable-png --disable-docs --disable-werror \
	--disable-install-blobs > configure.log 2>&1 || { tail -n 30 configure.log; exit 1; }
ninja qemu-system-i386 > ninja.log 2>&1 || { tail -n 30 ninja.log; exit 1; }

cat > "$dir/qemu-cs4237b" <<START
#!/bin/sh
exec "$dir/source/build/qemu-system-i386" -L "$dir/source/pc-bios" \\
	-L /usr/share/seabios -L /usr/share/qemu "\$@"
START
chmod 755 "$dir/qemu-cs4237b"
"$dir/qemu-cs4237b" -device cs4231a,help > /dev/null
echo "build-qemu.sh: $dir/qemu-cs4237b"
