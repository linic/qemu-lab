#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Which instructions does each of QEMU's processors really refuse? Prints
# a table, one column for each CPU model. docs/cpu-models.md has the
# results and what to make of them.
#
# usage: probes/cpu/cpu.sh user [MODEL ...]
#          one program at a time on the host's kernel (qemu-i386): instant
#        probes/cpu/cpu.sh KERNEL INITRD [MODEL ...]
#          in a whole emulated PC, booted once for each model

set -eu
lab=$(cd "$(dirname "$0")/../.." && pwd)
if [ "$1" = user ]; then
	shift
else
	kernel=$1 initrd=$2
	shift 2
fi
[ $# -gt 0 ] || set -- 486 pentium pentium2 pentium3
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$lab/probes/cpu/build.sh" "$work/probe"

# Every model at once: each is one process that waits for no other.
for model in "$@"; do
	if [ -z "${kernel:-}" ]; then
		sh "$work/probe/run.sh" qemu-i386 -cpu "$model" > "$work/$model" 2>&1 || true
	else
		CPU=$model "$lab/boot/qemu.sh" -m "${MACHINE:-pentium3-128mb}" -s first -o raw \
			"$kernel" "$initrd" "$work/probe" > "$work/$model" 2>&1 || true
	fi &
done
wait

qemu-system-i386 --version | head -n 1
printf '%-10s' ''
for model in "$@"; do printf ' %-13s' "$model"; done
echo
answered=yes
# shellcheck disable=SC2013 # one line of words
for name in $(cat "$work/probe/instructions"); do
	printf '%-10s' "$name"
	for model in "$@"; do
		said=$(awk -v name="$name" '$1 == name { print $2, $3 }' "$work/$model")
		# No answer: usually a kernel compiled for a newer processor.
		[ -n "$said" ] || { said='no answer'; answered=no; }
		printf ' %-13s' "$said"
	done
	echo
done
for model in "$@"; do echo "$model: $(grep '^CPUID says' "$work/$model" || tail -n 3 "$work/$model")"; done
[ "$answered" = yes ]
