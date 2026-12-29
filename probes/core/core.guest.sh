#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: 2026 linic <linic@hotmail.ca>
#
# In the guest, as the user tc: does everything in this core.gz work? One
# line a check, "ok" or "FAIL"; the exit status is the number of failures.
#
# It touches each program that Tiny Core 17.1's core.gz is made of at least
# once: when a library is missing or built wrong, the program that links it
# doesn't start. Tiny Core's start-up itself (busybox, udev, the modules,
# the scripts) has already run by then.
#
# core.sh puts a system's own checks beside this file (checks.sh), read at
# the end, and the names of the checks that it can't pass (skip.txt).

here=$(cd "$(dirname "$0")" && pwd)
skip=$(cat "$here/skip.txt" 2> /dev/null)

failures=0

# check NAME COMMAND...: run COMMAND, print its first line of output.
check()
{
  name=$1
  shift
  if [ -n "$skip" ] && printf '%s\n' "$skip" | grep -qxF "$name"; then
    echo "skip  $name"
    return 0
  fi
  if out=$("$@" 2>&1); then
    echo "ok    $name: $(echo "$out" | head -n 1)"
  else
    echo "FAIL  $name (exit $?): $(echo "$out" | head -n 3 | tr '\n' ' ')"
    failures=$((failures + 1))
  fi
}

echo "== $(sed -n 's/^PRETTY_NAME=//p' /etc/os-release) on $(uname -m), Linux $(uname -r)"

# glibc, the loader, ldd (Tiny Core's script), locale
check "glibc" /lib/libc.so.6
check "ldd" ldd /bin/busybox
check "locale" locale
# busybox and its suid twin
check "busybox" busybox true
check "busybox.suid is setuid" test -u /bin/busybox.suid
check "ping (busybox.suid)" sh -c 'ls -l /bin/ping | grep -q busybox.suid'
# sudo (and with it libcrypt, zlib, libutil)
check "sudo" sudo -n true
check "visudo -c" sudo visudo -c
# uClibc's ldconfig, writing the cache glibc's loader reads
check "ldconfig" sudo ldconfig
check "ld.so.cache read back" sh -c 'sudo ldconfig -p | grep -q libc.so.6'
# util-linux, e2fsprogs
check "blkid" blkid -V
check "uuidgen" uuidgen
check "mke2fs" sh -c 'dd if=/dev/zero of=/tmp/fs.img bs=1k count=2048 2> /dev/null && mke2fs -q -F /tmp/fs.img'
check "e2fsck" e2fsck -fn /tmp/fs.img
check "tune2fs" tune2fs -l /tmp/fs.img
rm -f /tmp/fs.img
# udev
check "udevd runs" pidof udevd
check "udevadm" udevadm --version
# the modules (modules.gz) and modprobe
# shellcheck disable=SC2016
check "modules loaded" sh -c 'test "$(lsmod | wc -l)" -gt 1'
# cpuid: in modules.gz, and nothing loads it at boot.
check "modprobe" sudo modprobe cpuid
# pcmciautils (and libsysfs)
check "pccardctl" pccardctl -V
# zsync, bcrypt
check "zsync" zsync -V
# bcrypt asks its password on the terminal: just check it starts.
check "bcrypt" sh -c 'bcrypt 2>&1 | grep -qi usage'
# Tiny Core's own programs and scripts
check "rotdash" test -x /usr/bin/rotdash
check "tce-load" sh -c 'command -v tce-load'
check "tc-config ran" test -d /usr/local/tce.installed
# terminfo, the PXE loader
check "terminfo" test -f /usr/share/terminfo/l/linux
check "pxelinux.0" test -s /usr/share/syslinux/pxelinux.0
# libstdc++ (and libgcc_s): nothing in core.gz uses them; check they load
check "libstdc++ loads" sh -c 'LD_TRACE_LOADED_OBJECTS=1 /lib/ld-linux.so.2 /usr/lib/libstdc++.so.6 > /dev/null'

# The system's own checks.
if [ -f "$here/checks.sh" ]; then
  echo "== this system's own checks"
  # shellcheck source=/dev/null
  . "$here/checks.sh"
fi

echo "== $failures failure(s)"
exit "$failures"
