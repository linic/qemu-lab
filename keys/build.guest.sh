#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest: compile the C program that is here with Tiny Core's own
# compiler. See build.sh.
# shellcheck disable=SC2013 # names, on one line
for name in $(cat "$LAB/load"); do tce-load -i "$LAB/ext/$name.tcz" > /tmp/load.log 2>&1 || { cat /tmp/load.log; exit 1; }; done
for source in "$LAB"/*.c; do
	program=$LAB_ARTIFACTS/$(basename "$source" .c)
	gcc -march=i486 -O2 -Wall -Werror -s -o "$program" "$source" -lX11 && ls -l "$program" || exit 1
done
