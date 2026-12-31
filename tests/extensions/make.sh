#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Make three small extensions, for the lab's own tests:
#
#   lab-hello.tcz       a command, a start-up script that writes its
#                       settings, and a static program
#   lab-hello-doc.tcz   its manual
#   lab-hello-all.tcz   nothing, but its .dep brings the other two
#
# An extension is a squashfs image laid out like /, so mksquashfs is all it
# takes. (A real one also has a .info, a .list and more, for people and for
# the mirrors.)
#
# usage: tests/extensions/make.sh DIR
# Needs mksquashfs (squashfs-tools) and gcc.

set -eu
out=$1
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

mkdir -p "$work/lab-hello/usr/local/bin" "$work/lab-hello/usr/local/tce.installed"
cat > "$work/lab-hello/usr/local/bin/lab-hello" <<'X'
#!/bin/sh
cat /usr/local/etc/lab-hello.conf
X
# A program with no library, which ends at once: system call 1 is exit.
# probes/cpu/build.sh explains the options.
# shellcheck disable=SC2016 # $0x80 is for the assembler
echo 'void _start(void) { __asm__("int $0x80" : : "a"(1), "b"(0)); }' |
	gcc -m32 -march=i386 -nostdlib -static -ffreestanding -fno-pie -no-pie -fcf-protection=none \
		-x c -o "$work/lab-hello/usr/local/bin/lab-static" -
# tce-load runs this file, as root, once the extension is loaded.
cat > "$work/lab-hello/usr/local/tce.installed/lab-hello" <<'X'
#!/bin/sh
mkdir -p /usr/local/etc
echo "hello from an extension" > /usr/local/etc/lab-hello.conf
X
chmod 755 "$work/lab-hello/usr/local/bin/lab-hello" "$work/lab-hello/usr/local/tce.installed/lab-hello"
mkdir -p "$work/lab-hello-doc/usr/local/share/doc/lab-hello"
echo "Run lab-hello." > "$work/lab-hello-doc/usr/local/share/doc/lab-hello/README"
mkdir -p "$work/lab-hello-all/usr"

for name in lab-hello lab-hello-doc lab-hello-all; do
	mksquashfs "$work/$name" "$out/$name.tcz" -noappend -all-root -quiet -no-progress > /dev/null
	(cd "$out" && md5sum "$name.tcz" > "$name.tcz.md5.txt")
done
printf 'lab-hello.tcz\nlab-hello-doc.tcz\n' > "$out/lab-hello-all.tcz.dep"
