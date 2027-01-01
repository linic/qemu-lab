#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Boot a Tiny Core in QEMU, run one probe in it, and print what the probe
# said. A probe is a folder with a run.sh; everything beside run.sh travels
# with it.
#
#   1. The lab's guest scripts are added to core.gz (boot/initrd.sh).
#   2. The probe's folder becomes a disk, with a mark at its start, so
#      that the guest writes on the lab's disk and on no other.
#   3. QEMU boots, always with -accel tcg: it then translates every
#      instruction itself and can refuse those that -cpu lacks. With KVM
#      the real processor would run them all.
#   4. The guest runs run.sh, puts its output on the disk and powers off,
#      which ends QEMU.
#   5. The output is read from the disk image, with no mount and no root.
#
# usage: boot/qemu.sh -m MACHINE [options] KERNEL INITRD PROBE_DIR
#        boot/qemu.sh -m MACHINE [options] -b KIND:IMAGE PROBE_DIR
#        boot/qemu.sh -m MACHINE [options] -i KERNEL INITRD [DIR]
#
#   -m MACHINE   a file of machines/, by name: processor, RAM, cards
#   -s START     when the probe runs, and as whom:
#                  tc     (the default) after Tiny Core's start-up, as the
#                         user tc, who may use sudo and tce-load
#                  root   the same, as root
#                  first  as the first process: Tiny Core's own start-up
#                         never runs. Quicker, for a question to the kernel
#   -i           no probe: a shell in this terminal. DIR is on the disk.
#                "sudo poweroff" leaves, or Ctrl-a then x
#   -o ANSWER    how the output comes back. "disk" (the default): an ext2
#                disk, which the probe can also write files on. "raw": the
#                bare text on a blank disk, for a guest without ext2; the
#                probe then travels in the initramfs, so in RAM
#   -d DIR       keep everything in DIR, which it empties of an earlier
#                run's first: output.txt, serial.log (the serial console:
#                "tail -f" it to follow), artifacts/ (what the probe left in
#                $LAB_ARTIFACTS), screen.png (the screen, after a timeout)
#   -t           show what the probe prints on the guest's screen too (tty1),
#                for a film. Without it, that goes to the serial console, and
#                the screen has Tiny Core's prompt. Not with -b
#   -p           plug in a sound card. What the guest plays goes to
#                DIR/audio.wav (give -d too). CARD, from the environment, is
#                QEMU's options for another card (-device AC97,audiodev=lab)
#   -c           plug in a sound card that can also record, joined by cables
#                (boot/cables.sh): a guest alone hears what it plays itself,
#                and each of two guests hears the other. DIR/audio.wav holds
#                what the guest played, as with -p
#   -n NETWORK   "none" (the default); "user": QEMU's NAT, where the host
#                is 10.0.2.2; "user,OPTIONS": the same with more -nic
#                options (guestfwd=...); "dhcp": the same as "user", but
#                Tiny Core asks for its address itself, during its start-up,
#                as on most networks; "peer:N:GROUP:PORT": guest number N on
#                a network shared with others (boot/peers.sh)
#   -b KIND:IMAGE  boot from a medium instead of KERNEL and INITRD. KIND is
#                cd, disk or usb. The image's own core.gz must hold the
#                lab's guest scripts already (boot/initrd.sh adds them)
#   -a WORDS     more boot codes, for the kernel's command line.
#                CONSOLE=/dev/ttyS0 puts Tiny Core's start-up messages in
#                serial.log, and not on the screen; every program of the
#                guest then has TERM=vt102
#   -x OPTIONS   more options for QEMU (split at spaces). -a and -x can be
#                given more than once
#   -w COMMAND   a command to run on the host, beside the guest: it films
#                the screen, types, waits for a sound (film/). It finds
#                QEMU's side in the folder $LAB_RUN: monitor.in takes
#                monitor commands, serial.log grows, and a file "stopped"
#                appears once QEMU has ended. $LAB_OUT is the results'
#                folder. Can be given more than once
#
# A machine's settings can be changed for one run from the environment:
#   RAM=48 boot/qemu.sh -m pentium-32mb ...
#
# Exit status: run.sh's own (123 for anything above 123), or
#   124  the time ran out
#   125  something failed on the host: QEMU, a -w command, or the options
#   126  the guest stopped without an answer (a kernel panic, usually)
#
# Needs qemu-system-i386, cpio, gzip, and mke2fs and debugfs from e2fsprogs.

set -eu
# Debian keeps mke2fs and debugfs out of a user's PATH.
PATH=$PATH:/usr/sbin:/sbin
lab=$(cd "$(dirname "$0")/.." && pwd)
say() { echo "qemu.sh: $*"; }
die() { say "$*" >&2; exit 125; }
usage() { sed -n 's/^# \(usage: .*\)/\1/p; s/^#        \(boot.*\)/       \1/p' "$0" >&2; exit 125; }

machine='' start=tc answer=disk network=none medium='' words='' options='' out='' beside='' sound=no screen=''
while getopts m:s:io:d:tpcn:b:a:x:w: option; do
	case $option in
	m) machine=$OPTARG ;;
	s) start=$OPTARG ;;
	i) start=interactive ;;
	o) answer=$OPTARG ;;
	d) out=$OPTARG ;;
	t) screen=yes ;;
	p) sound=wav ;;
	c) sound=cables ;;
	n) network=$OPTARG ;;
	b) medium=$OPTARG ;;
	a) words="$words $OPTARG" ;;
	x) options="$options $OPTARG" ;;
	w) beside="$beside$OPTARG
" ;;
	*) usage ;;
	esac
done
shift $((OPTIND - 1))
if [ -n "$medium" ]; then
	[ $# -eq 1 ] || usage
	[ -z "$screen" ] || die "-t isn't for -b: the guest scripts on the medium have their settings already (boot/initrd.sh)"
	probe=$1
else
	if [ "$start" != interactive ] || [ $# -ne 2 ]; then [ $# -eq 3 ] || usage; fi
	kernel=$1 initrd=$2 probe=${3:-}
	[ -f "$kernel" ] || die "no kernel $kernel (tinycore/download.sh gets Tiny Core's)"
	[ -f "$initrd" ] || die "no initramfs $initrd (tinycore/download.sh gets Tiny Core's)"
fi
[ "$start" = interactive ] || [ -f "$probe/run.sh" ] || die "no run.sh in $probe"
[ -z "$probe" ] || [ -d "$probe" ] || die "no folder $probe"
case $answer in disk | raw) ;; *) die "-o is disk or raw, not $answer" ;; esac
[ "$sound" = no ] || [ -n "$out" ] || die "-p and -c need -d DIR: the sound goes to DIR/audio.wav"
case " $words " in
*" console="*) die "-a can't change console=: the lab reads the serial console" ;;
esac
case " $options " in
*" -accel "* | *" -enable-kvm "*) die "-x can't change -accel: the lab always emulates the processor (docs/cpu-models.md)" ;;
esac
for tool in mke2fs debugfs cpio; do command -v "$tool" > /dev/null || die "no $tool: apt-get install e2fsprogs cpio"; done

# The machine. Its file only sets what the environment hasn't (see
# machines/README.md).
if [ -z "$machine" ] || [ ! -f "$lab/machines/$machine" ]; then
	die "-m is one of: $(cd "$lab/machines" && echo [!R]*)"
fi
# shellcheck disable=SC1090 # one of machines/
. "$lab/machines/$machine"
command -v "$QEMU" > /dev/null || die "no $QEMU: apt-get install qemu-system-x86"

work=$(mktemp -d)
qemu_pid='' beside_pids='' reader_pid='' cables_pid='' recorder_pid=''
# shellcheck disable=SC2317,SC2329 # called by the trap
clean_up() {
	for pid in $qemu_pid $reader_pid $recorder_pid $cables_pid; do kill "$pid" 2> /dev/null || true; done
	for pid in $beside_pids; do kill -- "-$pid" 2> /dev/null || true; done
	rm -rf "$work"
}
trap clean_up EXIT
trap 'exit 130' INT TERM

# Where the results go. QEMU's monitor can't take a space in a path.
out=${out:-$work/out}
mkdir -p "$out"
out=$(cd "$out" && pwd)
case $out in *[\ ,]*) die "-d $out: QEMU can't take a space or a comma in a path" ;; esac
rm -rf "$out/artifacts" "$out/output.txt" "$out/serial.log" "$out/screen.png" "$out/audio.wav"
mkdir "$out/artifacts"
: > "$out/serial.log"
ln -s "$out/serial.log" "$work/serial.log"

# The lab's disk. "disk": the probe's files on ext2, with half as much
# room again and 16 MB. "raw": 1 MB of zeros.
if [ "$answer" = disk ]; then
	used=1
	[ -z "$probe" ] || used=$(du -sm "$probe" | cut -f 1)
	mke2fs -q -t ext2 -L qemu-lab -d "${probe:-$out/artifacts}" "$work/disk.img" "$((used + used / 2 + 16))M" > "$work/mke2fs.log" 2>&1 ||
		{ cat "$work/mke2fs.log"; die "mke2fs failed"; }
else
	dd if=/dev/zero of="$work/disk.img" bs=1M count=1 2> /dev/null
fi
# The mark that the guest looks for. ext2 leaves its first 1,024 bytes
# to boot loaders, so the mark fits in either kind of disk.
mark='qemu-lab disk'
echo "$mark" | dd of="$work/disk.img" conv=notrunc 2> /dev/null

# QEMU's command line, added to piece by piece with "set --", the only
# list that a POSIX shell has.
set -- -accel tcg -cpu "$CPU" -m "$RAM" -no-reboot

case $DISK in
ide) set -- "$@" -drive "file=$work/disk.img,format=raw,if=ide,index=1,media=disk" ;;
virtio) set -- "$@" -drive "file=$work/disk.img,format=raw,if=virtio" ;;
*) die "$machine: DISK is ide or virtio, not $DISK" ;;
esac

peer=''
case $network in
none) set -- "$@" -nic none ;;
dhcp) set -- "$@" -nic "user,model=$NET_CARD" ;;
user | user,*) set -- "$@" -nic "$network,model=$NET_CARD" ;;
peer:*:*:*)
	# A UDP multicast group that never leaves this computer
	# (localaddr=127.0.0.1): every guest hears every frame, as on a hub.
	peer=$(echo "$network" | cut -d : -f 2)
	set -- "$@" -nic "socket,mcast=$(echo "$network" | cut -d : -f 3-),localaddr=127.0.0.1,model=$NET_CARD,mac=$(printf '52:54:00:50:00:%02x' "$peer")"
	;;
*) die "-n is none, user, user,OPTIONS, dhcp or peer:N:GROUP:PORT, not $network" ;;
esac
# Otherwise the lab gives the guest its address (boot/guest/net.sh), and
# Tiny Core needn't look for a DHCP server, which isn't always there.
case $network in none | dhcp) ;; *) words="nodhcp $words" ;; esac

audio="wav,id=lab,path=$out/audio.wav"
if [ "$sound" = cables ]; then
	. "$lab/boot/cables.sh"
	"$QEMU" -audiodev help | grep -qx pa || die "this QEMU has no PulseAudio in it (\"$QEMU -audiodev help\" lists no pa)"
	# boot/peers.sh has started the cables of two guests, and set
	# LAB_CABLES.
	mine=${peer:-1} other=1
	if [ -z "${LAB_CABLES:-}" ]; then
		cables_start 1 "$work" || exit 125
	elif [ "$mine" = 1 ]; then
		other=2
	fi
	audio=$(cables_audio "$mine" "$other")
	"$lab/boot/cables.py" "guest_$mine" "$out/audio.wav" &
	recorder_pid=$!
	until [ -s "$out/audio.wav" ]; do
		kill -0 "$recorder_pid" 2> /dev/null || die "nothing records the cable"
		sleep 0.1
	done
fi
if [ "$sound" != no ]; then
	# shellcheck disable=SC2086 # $CARD is several words on purpose
	set -- "$@" -audiodev "$audio" ${CARD:--device AC97,audiodev=lab}
fi

if [ -n "$medium" ]; then
	image=${medium#*:}
	[ -f "$image" ] || die "no image $image"
	case $medium in
	cd:*) set -- "$@" -drive "file=$image,format=raw,if=ide,index=2,media=cdrom,readonly=on" -boot d ;;
	disk:*) set -- "$@" -drive "file=$image,format=raw,if=ide,index=0,media=disk,snapshot=on" -boot c ;;
	usb:*) set -- "$@" -device usb-ehci,id=ehci \
		-drive "id=stick,file=$image,format=raw,if=none,snapshot=on" \
		-device usb-storage,bus=ehci.0,drive=stick,bootindex=0 ;;
	*) die "-b is cd:IMAGE, disk:IMAGE or usb:IMAGE, not $medium" ;;
	esac
	what="$(basename "$image") as a ${medium%%:*}"
else
	LAB_NETWORK=${network%%[,:]*} LAB_PEER=$peer LAB_PEERS=${LAB_PEERS:-} LAB_CARD=$NET_CARD LAB_SCREEN=$screen \
		"$lab/boot/initrd.sh" -s "$start" -o "$answer" "$initrd" "$probe" "$work/initrd"
	# shellcheck disable=SC2153 # $WORDS is the machine's, $words is -a's
	set -- "$@" -kernel "$kernel" -initrd "$work/initrd" \
		-append "$("$lab/boot/initrd.sh" -w "$start") $WORDS $words"
	what="$(basename "$kernel") with $(basename "$initrd")"
fi

# What came back: the probe's output, and the files it left.
collect() {
	if [ "$answer" = disk ]; then
		debugfs -R "cat /output.txt" "$work/disk.img" > "$out/output.txt" 2> /dev/null || true
		debugfs -R "rdump /artifacts $work" "$work/disk.img" > /dev/null 2>&1 || true
		[ ! -d "$work/artifacts" ] || cp -R "$work/artifacts/." "$out/artifacts/"
	elif [ "$(head -c ${#mark} "$work/disk.img")" = "$mark" ]; then
		: > "$out/output.txt" # the mark is still there: nothing was written
	else
		tr -d '\0' < "$work/disk.img" > "$out/output.txt"
	fi
}

if [ "$start" = interactive ]; then
	say "$what on $CPU, $RAM MB. \"sudo poweroff\" leaves, or Ctrl-a then x"
	# mon:stdio: this terminal is the serial port and QEMU's monitor, by
	# turns (Ctrl-a then c). -nographic: no window.
	# shellcheck disable=SC2086 # $options is several words on purpose
	"$QEMU" "$@" -nographic -serial mon:stdio $options
	collect
	exit 0
fi

# Two monitors, QEMU's own command lines, on named pipes. One is for
# people: it takes the picture when the time runs out, and commands from
# whatever runs beside the guest. QMP is for programs, here for
# boot/requests.sh, which listens to the guest on the second serial port.
mkfifo "$work/monitor.in" "$work/monitor.out" "$work/qmp.in" "$work/qmp.out" "$work/ask.in" "$work/ask.out"
# shellcheck disable=SC2086 # $options is several words on purpose
set -- "$@" -display none -monitor "pipe:$work/monitor" -qmp "pipe:$work/qmp" \
	-serial "file:$out/serial.log" -serial "pipe:$work/ask" $options

say "$what on $CPU, $RAM MB, up to ${TIMEOUT}s"
[ "$out" = "$work/out" ] || say "to follow: tail -f $out/serial.log"
"$QEMU" "$@" 2> "$work/qemu.log" &
qemu_pid=$!

# The monitor repeats every command and answers it. Nobody reading would
# fill the pipe.
cat "$work/monitor.out" > "$work/monitor.log" 2> /dev/null &
reader_pid=$!

# What runs beside the guest, one command a line. setsid gives each one a
# process group of its own, so that stopping it also stops what it started
# ("kill -- -NUMBER" is for the whole group).
export LAB_RUN="$work" LAB_OUT="$out" LAB_PEER="$peer"
setsid "$lab/boot/requests.sh" < /dev/null &
requests_pid=$!
beside_pids=$requests_pid
while IFS= read -r command; do
	[ -n "$command" ] || continue
	setsid sh -c "$command" < /dev/null &
	beside_pids="$beside_pids $!"
done << EOF
$beside
EOF

seconds=0 timed_out=no
while kill -0 "$qemu_pid" 2> /dev/null; do
	if [ "$seconds" -ge "$TIMEOUT" ]; then
		timed_out=yes
		echo "screendump $out/screen.png -f png" > "$work/monitor.in"
		sleep 2
		kill "$qemu_pid" 2> /dev/null || true
		break
	fi
	sleep 1
	seconds=$((seconds + 1))
done
status=0
wait "$qemu_pid" || status=$?
qemu_pid=''
kill "$reader_pid" 2> /dev/null || true
reader_pid=''
if [ -n "$recorder_pid" ]; then
	kill "$recorder_pid" 2> /dev/null || true
	wait "$recorder_pid" || true
	recorder_pid=''
fi

# The commands beside it have 10 s to notice and finish. requests.sh waits
# for a guest that won't speak any more.
: > "$work/stopped"
[ -z "${LAB_MEET:-}" ] || : > "$LAB_MEET/ended.$peer"
kill -- "-$requests_pid" 2> /dev/null || true
wait "$requests_pid" 2> /dev/null || true
beside_pids=${beside_pids#"$requests_pid"}
beside_failed=no
for pid in $beside_pids; do
	waited=0
	while kill -0 "$pid" 2> /dev/null && [ "$waited" -lt 10 ]; do
		sleep 1
		waited=$((waited + 1))
	done
	if [ "$waited" -ge 10 ]; then
		say "a -w command was still running 10 s after QEMU ended"
		kill -- "-$pid" 2> /dev/null || true
	fi
	wait "$pid" || beside_failed=yes
done
beside_pids=''

collect
show_console() {
	if [ -s "$out/serial.log" ]; then
		say "the end of the serial console:"
		tail -n 25 "$out/serial.log"
	else
		say "nothing on the serial console (the kernel may have no driver for it)"
	fi
	if [ "$out" != "$work/out" ] && [ -f "$out/screen.png" ]; then say "the screen: $out/screen.png"; fi
}
if [ "$timed_out" = yes ]; then
	say "the time ran out after ${TIMEOUT}s"
	show_console
	exit 124
fi
cat "$out/output.txt"
if [ "$status" != 0 ]; then
	cat "$work/qemu.log"
	say "QEMU failed, with status $status"
	exit 125
fi
if [ "$beside_failed" = yes ]; then
	say "a -w command failed, beside the guest"
	exit 125
fi
last=$(tail -n 1 "$out/output.txt")
case $last in
"exit status: "*) ;;
*)
	say "the guest stopped without an answer"
	show_console
	exit 126
	;;
esac
result=${last#exit status: }
[ "$result" -le 123 ] || result=123
exit "$result"
