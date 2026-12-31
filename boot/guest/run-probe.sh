#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest, as root: find the lab's disk, run the probe, leave its
# output and its exit status on the disk, power off. Called by first.sh or
# by bootlocal.sh.
#
# The probe sees:
#   $LAB            the folder it's in, with the files that came with it:
#                   /mnt/sda, as Tiny Core names a disk's folder
#   $LAB_ARTIFACTS  a folder whose files come back to the host (empty when
#                   the answer is "raw")
#   $LAB_PEER       its number, on a network of several guests
#   $LAB_PEERS      how many they are
#   /lab/net.sh     functions for the network
#
# No "set -e": this must reach the poweroff whatever fails. And few
# commands: a small system may have no dd, od or ip.

# shellcheck disable=SC1091 # a path of the guest
. /lab/settings
say() { echo "lab: $*" > /dev/console; }

# The lab's disk is the one that starts with the mark, whatever its name:
# there may be others, and /dev/sda can exist with no disk behind it (Tiny
# Core's core.gz holds the device file). /proc/partitions lists the disks
# that the kernel really has.
find_disk() {
	while read -r _ _ _ name; do
		case $name in
		[shv]d[a-z])
			[ "$(head -c 13 "/dev/$name" 2> /dev/null)" = "qemu-lab disk" ] && echo "/dev/$name" && return
			;;
		esac
	done < /proc/partitions
}
waited=0
disk=$(find_disk)
while [ -z "$disk" ] && [ "$waited" -lt 30 ]; do
	sleep 1
	waited=$((waited + 1))
	disk=$(find_disk)
done
if [ -z "$disk" ]; then
	say "no lab disk found; the disks are:"
	cat /proc/partitions > /dev/console
	poweroff -f
	exit
fi

if [ "$ANSWER" = disk ]; then
	LAB=/mnt/${disk#/dev/}
	mkdir -p "$LAB"
	if ! mount "$disk" "$LAB"; then
		say "can't mount $disk: no ext2 in this kernel? Try the raw answer"
		poweroff -f
		exit
	fi
	LAB_ARTIFACTS=$LAB/artifacts
	output=$LAB/output.txt
	# The disk is root's. The probe's user gets this one folder.
	mkdir -p "$LAB_ARTIFACTS"
	chown "$RUN_AS" "$LAB_ARTIFACTS"
else
	LAB=/lab/probe
	LAB_ARTIFACTS=''
	output=/lab/output.txt
fi

# The port where the host listens to what the probe asks (boot/requests.sh):
# raw, so that no line is echoed or changed.
if [ -n "$LAB_ASK" ] && [ -c "$LAB_ASK" ]; then
	stty -F "$LAB_ASK" raw -echo 2> /dev/null || say "couldn't set $LAB_ASK to raw mode"
	chown "$RUN_AS" "$LAB_ASK"
fi

# The network, if there's one to set up.
# shellcheck disable=SC1091 # a path of the guest
. /lab/net.sh
case $LAB_NETWORK in none | dhcp) ;; *) lab_net_up > /dev/console 2>&1 ;; esac

# boot/qemu.sh -i: a person does the rest.
if [ -n "$LAB_INTERACTIVE" ]; then
	say "your folder is $LAB; \"sudo poweroff\" ends"
	exit
fi

say "running the probe as $RUN_AS"
# Into a file, not through a pipe: a program that the probe leaves behind
# keeps its output open, and a pipe would wait for that program to end.
# "tail -f" shows the file on the console as it grows, so that the host
# can follow, and sees how far a probe that hangs had come.
: > "$output"
tail -f "$output" > /dev/console 2> /dev/null &
tail_pids=$!
# boot/qemu.sh -t: the same on the screen, which starts empty (ESC c).
if [ -n "${LAB_SCREEN:-}" ]; then
	printf '\033c' > /dev/tty1
	tail -f "$output" > /dev/tty1 2> /dev/null &
	tail_pids="$tail_pids $!"
fi
if [ "$RUN_AS" = root ]; then
	export LAB LAB_ARTIFACTS LAB_PEER LAB_PEERS
	sh "$LAB/run.sh" >> "$output" 2>&1
	status=$?
else
	# su -l gives the environment of someone who logs in, so the names are
	# set again.
	su -l -c "export LAB=$LAB LAB_ARTIFACTS=$LAB_ARTIFACTS LAB_PEER=$LAB_PEER LAB_PEERS=$LAB_PEERS; sh $LAB/run.sh" \
		"$RUN_AS" >> "$output" 2>&1
	status=$?
	# What it left running would write after the last line, and keep files
	# of the disk open. That's also the shell which waits on the screen.
	# shellcheck disable=SC2046 # one argument for each process
	kill -9 $(ps -o pid,user | awk -v user="$RUN_AS" '$2 == user { print $1 }') 2> /dev/null
fi
sleep 1
# The status is on a line of its own, the last one.
[ -z "$(tail -c 1 "$output")" ] || echo >> "$output"
echo "exit status: $status" >> "$output"
sleep 1
# shellcheck disable=SC2086 # one argument for each process
kill $tail_pids 2> /dev/null

cd /
if [ "$ANSWER" = disk ]; then
	sync
	# Not umount: a probe may leave files of the disk in use (Tiny Core
	# mounts extensions where they lie). Read-only makes the kernel
	# write everything out and mark the file system clean.
	mount -o remount,ro "$LAB" || say "couldn't make $LAB read-only: a file open for writing?"
else
	cat "$output" > "$disk"
	sync
fi

# A probe of the shutdown itself leaves this file: the system then powers
# off its own way. Otherwise -f: straight to the kernel.
if [ -e "$LAB/clean-poweroff" ]; then
	say "done, powering off the system's way"
	poweroff
	sleep 600
fi
say "done"
poweroff -f
# The first process must not end: the kernel would panic.
sleep 60
