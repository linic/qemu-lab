# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
# What is TERM for the shell on the screen (tty1)? It can start after the
# probe does, so look for half a minute.
look() {
	for process in /proc/[0-9]*; do
		[ "$(readlink "$process/fd/0" 2> /dev/null)" = /dev/tty1 ] || continue
		tr '\0' '\n' < "$process/environ" 2> /dev/null | grep '^TERM='
	done
}
waited=0 term=$(look)
while [ -z "$term" ] && [ "$waited" -lt 30 ]; do
	sleep 1
	waited=$((waited + 1)) term=$(look)
done
echo "${term:-no shell on the screen}"
