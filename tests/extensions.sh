#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Can a repository that makes extensions test them with extensions.mk? A
# repository made here, with three extensions of a few bytes
# (tests/extensions/make.sh) and a Makefile that has only what the lab asks
# for.
#
# usage: tests/extensions.sh [settings|test|console|screen|peers|film|sound|cables]...
#   nothing: all of them. "settings" boots nothing.
# Needs mksquashfs (squashfs-tools), gcc, ffmpeg for the films, and pulseaudio and
# pulseaudio-utils for "cables".

set -u
cd "$(dirname "$0")/.." || exit 1
. tests/check.sh
lab=$PWD
work=$(mktemp -d)
trap 'rm -rf "$log" "${work:?}"' EXIT

mkdir -p "$work/test"
tests/extensions/make.sh "$work/out" || exit 1
ln -s "$lab" "$work/qemu-lab"
cp tests/extensions/test/*.sh "$work/test/"
cat > "$work/test/run.sh" <<'X'
#!/bin/sh
echo "alone=$TCZ_ALONE version=$TCZ_VERSION mine=${MY_OWN:-}"
lab-hello
ls /usr/local/tce.installed > "$TCZ_ARTIFACTS/loaded"
X
cat > "$work/Makefile" <<X
QEMU_EXTENSIONS_DIR = out
QEMU_EXTENSIONS     = lab-hello lab-hello-doc lab-hello-all
QEMU_NEEDS          = built
QEMU_CACHE_DIR      = $lab/cache
QEMU_VARIABLES      = TCZ_VERSION=1.5 MY_OWN=yes
include qemu-lab/extensions.mk
all:
	@echo "the default target"
.PHONY: built late
late:
	mv later out
built:
	@echo "building" | tee -a built.log
X
# in_repository ARGUMENT...: make, there.
in_repository() { make -C "$work" --no-print-directory "$@"; }
# holds WHAT COMMAND...: for something that prints nothing.
holds() {
	holds_what=$1
	shift
	if "$@" > /dev/null 2>&1; then echo "ok    $holds_what"; else echo "FAIL  $holds_what"; failures=$((failures + 1)); fi
}
artifacts=$work/build/qemu-test/artifacts

settings() {
	check 0 "the default target" "the default target stays the repository's" in_repository
	check 2 "set QEMU_EXTENSIONS_DIR" "without the folder, it says what to set" in_repository QEMU_EXTENSIONS_DIR=
	check 2 "TEST_LOAD is yes or no" "TEST_LOAD=later" in_repository TEST_LOAD=later
	check 2 "TEST_SCREEN is yes or no" "TEST_SCREEN=big" in_repository TEST_SCREEN=big
	check 0 "qemu.sh .* -t " "TEST_SCREEN=yes reaches the command" in_repository -n qemu-test TEST_SCREEN=yes
	check 0 "the default target" "without a name, the other targets work" in_repository QEMU_EXTENSIONS=
	check 2 "set QEMU_EXTENSIONS, the names" "and one that boots says what to set" in_repository qemu-disk QEMU_EXTENSIONS=
	check 0 "lab-hello-doc" "names that exist only once the extensions are made" sh -c \
		"mv '$work/out' '$work/later' && make -C '$work' qemu-disk QEMU_NEEDS=late \
		'QEMU_EXTENSIONS=\$(basename \$(notdir \$(shell ls out/*.tcz 2>/dev/null)))' && cat '$work/build/qemu-disk/tcz-test.env'"
	check 2 'not "mp3"' "QEMU_AUDIO=mp3" in_repository QEMU_AUDIO=mp3 QEMU_PEERS_AUDIO=
	check 0 "peers.sh 2 build/qemu-peers -c " "two guests get the main test's sound card" in_repository -n qemu-test-peers \
		QEMU_AUDIO=cables PEERS_TEST_SCRIPT=test/run.sh
	check 0 "peers.sh 2 build/qemu-peers  -m" "or none" in_repository -n qemu-test-peers \
		QEMU_AUDIO=wav QEMU_PEERS_AUDIO= PEERS_TEST_SCRIPT=test/run.sh
	check 2 '"nothing-like-it" isn.t one' "BOOT with an extension that isn't there" in_repository qemu-boot BOOT=nothing-like-it
	check 2 "name an extension" "qemu-boot without BOOT" in_repository qemu-boot
	check 2 "set PEERS_TEST_SCRIPT" "qemu-test-peers without a script" in_repository qemu-peers-disk
	check 2 "needs a vmlinuz" "a QEMU_TINYCORE with nothing in it" in_repository qemu-tinycore QEMU_TINYCORE="$work/test"
	check 0 "CPU=pentium2" "a setting reaches the command" in_repository -n qemu-test QEMU_CPU=pentium2
	check 0 "FPS='12' .* CODEC='mpeg4'" "a film's settings reach the command" in_repository -n qemu-video QEMU_VIDEO_CODEC=mpeg4
	check 2 'not "divx"' "QEMU_VIDEO_CODEC=divx" in_repository QEMU_VIDEO_CODEC=divx
	probe="$work/build/half"
	check 0 "1 extensions" "a probe" extensions/probe.sh -t "$work/test/run.sh" "$probe" "$work/out/lab-hello.tcz"
	check 1 "no file $work/gone" "the same with a file that is missing" extensions/probe.sh -t "$work/test/run.sh" -f "$work/gone" "$probe" "$work/out/lab-hello.tcz"
	holds "leaves the earlier one as it was" [ -f "$probe/tcz-test.env" ]
	check 1 "can't be given" "a failure later on" extensions/probe.sh -t "$work/test/run.sh" -v "A=it's" "$probe" "$work/out/lab-hello.tcz"
	check 0 "1 extensions" "isn't in the way of the next run" extensions/probe.sh -t "$work/test/run.sh" "$probe" "$work/out/lab-hello.tcz"
	check 0 "lab-hello-doc" "a .dep's tree is on the disk" sh -c \
		"make -C '$work' qemu-disk QEMU_EXTENSIONS=lab-hello-all && ls '$work/build/qemu-disk/extensions'"
}
test_() {
	check 0 "alone=lab-hello-all version=1.5 mine=yes" "make test: all of them, then two alone" in_repository test TEST_ALONE="lab-hello lab-hello-all"
	check 0 "hello from an extension" "what it printed is there" cat "$work/build/qemu-test/output.txt"
	check 0 "^ok: .* 1 of them static" "a static program isn't asked for its libraries" cat "$work/build/qemu-test/output.txt"
	holds "lab-hello alone came without the manual" sh -c "! grep -q doc '$work/build/qemu-alone/lab-hello/artifacts/loaded'"
	check 0 "lab-hello-doc" "lab-hello-all alone brought it" cat "$work/build/qemu-alone/lab-hello-all/artifacts/loaded"
	before=$(cat "$work/built.log")
	check 0 "CPU: Pentium II" "make qemu-boot, on another processor" in_repository qemu-boot BOOT=lab-hello QEMU_CPU=pentium2
	holds "and it built nothing again" [ "$before" = "$(cat "$work/built.log")" ]
}
console() {
	check 0 "exit status: 0" "typing on the console, with a framebuffer" in_repository qemu-test TEST_SCRIPT=test/console.sh QEMU_BOOTCODES=vga=788
	check 0 "800 x 600" "the picture is the framebuffer's" file "$artifacts/console-after.png"
	holds "and the command shows" sh -c "! cmp -s '$artifacts/console-before.png' '$artifacts/console-after.png'"
}
screen() {
	check 0 "the screen has it" "what a test prints is on the screen too" in_repository qemu-test TEST_SCRIPT=test/screen.sh TEST_SCREEN=yes
}
peers() {
	# With "-KERNEL" for the kernel's release, as Tiny Core's .dep files do.
	check 0 "guest 3 heard guest 2 over IPv6" "three guests, IPv4 and IPv6" in_repository qemu-test-peers \
		QEMU_PEERS=3 PEERS_TEST_SCRIPT=test/peers.sh TEST_DEPS=ipv6-netfilter-KERNEL
	check 0 "^12$" "each heard each other one, both ways" sh -c "cat '$work'/build/qemu-peers/peer-?/output.txt | grep -c '^ok: guest . heard'"
}
film() {
	check 0 "qemu-peers-video.mp4: " "two guests filmed, up to a chapter" in_repository qemu-video-peers \
		PEERS_TEST_SCRIPT=test/peers.sh QEMU_VIDEO_START="== test/" QEMU_VIDEO_END="== heard"
	check 0 "1456,408" "both screens are in it" ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$work/build/qemu-peers-video.mp4"
	check 0 "sending" "and its chapters" ffprobe -v error -show_entries chapter_tags=title -of csv=p=0 "$work/build/qemu-peers-video.mp4"
}
notes() {
	for hz in 440 660; do
		ffmpeg -v error -y -f lavfi -i "sine=frequency=$hz:duration=2:sample_rate=44100" -ac 2 -c:a pcm_s16le "$work/$hz.wav" < /dev/null
	done
}
sound() {
	notes
	set -- TEST_DEPS=alsa TEST_SCRIPT=test/notes.sh "TEST_FILES=$work/440.wav $work/660.wav" QEMU_RAM=160
	check 0 "the guest kept up" "make qemu-video, with its sound" in_repository qemu-video "$@" \
		QEMU_VIDEO_SOUNDS=2 QEMU_VIDEO_START="== silence" QEMU_VIDEO_END="== the end"
	check 0 "note 660" "and its chapters" ffprobe -v error -show_entries chapter_tags=title -of csv=p=0 "$work/build/qemu-video.mp4"
	check 0 "sound in 4.0" "film/heard.sh, on what the guest played" film/heard.sh --min-seconds 3.5 "$work/build/qemu-test/audio.wav"
}
cables() {
	notes
	check 0 "guest 2: sound from" "two guests wired to each other, filmed with their sound" in_repository qemu-video-peers \
		QEMU_AUDIO=cables PEERS_TEST_SCRIPT=test/call.sh TEST_DEPS=alsa "TEST_FILES=$work/440.wav $work/660.wav" QEMU_RAM=160 \
		QEMU_VIDEO_START="== guest 1 calls" QEMU_VIDEO_END="== the end"
	video=$work/build/qemu-peers-video.mp4
	ffmpeg -v error -y -i "$video" "$work/film.wav" < /dev/null
	check 0 "right .* 660 Hz" "guest 1 on the left, guest 2 on the right" probes/sound/tones.py hear "$work/film.wav" 440 660 1.5
	check 0 "^0.0*,guest 1 calls" "the first chapter is the one asked for" ffprobe -v error \
		-show_entries chapter=start_time:chapter_tags=title -of csv=p=0 "$video"
	check 0 "mono .* 440 Hz" "guest 2 recorded guest 1" probes/sound/tones.py hear "$work/build/qemu-peers/peer-2/artifacts/heard.wav" 440 0 1.5
	check 0 "mono .* 660 Hz" "guest 1 recorded guest 2" probes/sound/tones.py hear "$work/build/qemu-peers/peer-1/artifacts/heard.wav" 660 0 1.5
	check 125 "not 3" "three guests can't be wired" boot/peers.sh 3 "$work/three" -c -m 486 none none none
}

[ $# -gt 0 ] || set -- settings test console screen peers film sound cables
for part; do
	case $part in
	test) test_ ;;
	settings | console | screen | peers | film | sound | cables) $part ;;
	*) echo "extensions.sh: no part $part" >&2; exit 1 ;;
	esac
done
results
