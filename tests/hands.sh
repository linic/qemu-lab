#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Runs beside the guest of tests/probes/hands (boot/qemu.sh -w): every
# character that film/hands.sh knows, slowly and fast, then the pointer.
# A picture before and after hiding it goes to $PICTURES.

set -eu
cd "$(dirname "$0")/.."
lab=$PWD
. film/hands.sh
# shellcheck disable=SC1003 # the last one is a backslash, on purpose
all='abcXYZ019 -_=+.>,</?;:"[{]}|`~!@#$%^&*()\'
wait_for 100 console_says "== ready"
type_text "echo '$all' > /tmp/slow" 10
press ret
type_text "echo '$all' > /tmp/fast" 40
press ret
sleep 1
monitor "screendump $PICTURES/pointer.png -f png"
hide_pointer
sleep 0.5
monitor "screendump $PICTURES/hidden.png -f png"
# The pointer is off the window now, and the keys go nowhere.
type_text "echo lost > /tmp/hidden" 20
press ret
# Back over the window: 150 steps left and up.
for _ in 1 2 3 4 5; do move_pointer -30 -30; done
sleep 0.5
type_text "touch /tmp/over" 20
press ret
