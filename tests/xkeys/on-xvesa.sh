#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Does xkeys work on Tiny Core's Xvesa? Compile it and xevents.c in Tiny
# Core, then compare in a guest (on-xvesa.guest.sh).

set -eu
cd "$(dirname "$0")/../.."
tinycore/download.sh cache/tinycore
keys/build.sh tests/xkeys/xevents.c
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
tests/extensions/make.sh "$work/out"
extensions/probe.sh -t tests/xkeys/on-xvesa.guest.sh -f cache/xevents/xevents -n Xvesa -x "$work/probe" "$work/out/lab-hello.tcz"
RAM=160 boot/qemu.sh -m 486 cache/tinycore/vmlinuz cache/tinycore/core.gz "$work/probe"
