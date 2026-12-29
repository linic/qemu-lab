# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
# In the guest: load each extension and print what is left of the root
# file system's inodes and of the RAM. See inodes.sh.
show() {
	printf '%-28s inodes %s used, %s free; MemAvailable %s kB\n' "$1" \
		"$(df -i / | awk 'NR == 2 { print $3 }')" "$(df -i / | awk 'NR == 2 { print $4 }')" \
		"$(awk '/^MemAvailable/ { print $2 }' /proc/meminfo)"
}
grep ' / ' /proc/mounts
show "at boot"
failed=0
# shellcheck disable=SC2013 # one name a line
for e in $(cat "$LAB/load"); do
	if tce-load -i "$LAB/ext/$e.tcz" > /tmp/load.out 2>&1; then
		show "$e"
	else
		show "$e (FAILED)"
		tail -n 3 /tmp/load.out
		failed=1
	fi
done
exit "$failed"
