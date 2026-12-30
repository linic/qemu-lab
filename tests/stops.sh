#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# What a busy computer does to a guest, but every time: once the guest
# plays, stop its QEMU three times, for 0.06 s. For boot/qemu.sh -w.

set -u
until [ "$(stat -c %s "$LAB_OUT/audio.wav" 2> /dev/null || echo 0)" -gt 100000 ]; do
	[ ! -e "$LAB_RUN/stopped" ] || { echo "stops.sh: the guest played nothing" >&2; exit 1; }
	sleep 0.1
done
qemu=$(pgrep -f "^[^ ]*qemu-system.*$LAB_OUT/serial.log") || { echo "stops.sh: no QEMU to stop" >&2; exit 1; }
for _ in 1 2 3; do
	kill -STOP "$qemu"
	sleep 0.06
	kill -CONT "$qemu"
	sleep 0.5
done
