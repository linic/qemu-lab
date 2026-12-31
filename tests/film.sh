#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Do picture and sound stay together, and do the hands work?
#
# usage: tests/film.sh [join|guest|hands]...
#   join   film/join.py alone, with recordings made up by
#          tests/film-fake.py: seconds, and no guest
#   guest  a real guest, filmed
#   hands  keys and the pointer, on Xvesa
#   nothing: all of them
# Needs ffmpeg.

set -u
cd "$(dirname "$0")/.." || exit 1
. tests/check.sh
out=$(mktemp -d)
trap 'rm -rf "$log" "${out:?}"' EXIT

# fake KIND [OPTION OF join.py ...]
fake() {
	kind=$1
	shift
	tests/film-fake.py "$out/$kind" "$kind" && film/join.py "$@" "$out/$kind" "$out/$kind.mp4"
}
shows() { ffprobe -v error -select_streams v:0 -show_entries stream=width,height,duration -of csv=p=0 "$1"; }
# How loud people find it, in LUFS.
loudness() { ffmpeg -hide_banner -nostats -i "$1" -af ebur128 -f null - 2>&1 | sed -n 's/^ *I: *\(.*\) LUFS$/\1/p'; }
# codec,pictures a second,how many there are
pictures() { ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=codec_name,avg_frame_rate,nb_read_frames -of csv=p=0 "$1"; }
chapters() { ffprobe -v error -show_entries chapter_tags=title -of csv=p=0 "$1"; }

join() {
	check 0 "after 4.1. s of silence" "three sounds, at their places" fake good
	check 0 "after 4.[01]. s of silence" "the same, looked at 12 times a second" fake coarse
	check 0 "WARNING: 10.0 s of sound took 11.0 s" "a guest that is a little slow" fake slow
	check 0 "WARNING: 5 sounds, not 1" "a guest whose card runs dry" fake dry --sounds 1
	check 0 "the film is silent" "no sound at all" fake mute
	for kind in good coarse; do
		check 0 "picture after sound" "in the film ($kind), they change together" tests/film-measure.py "$out/$kind.mp4" 3 0.1
	done
	check 0 "^h264,12/1,14[34]\$" "as many pictures as were taken, and no copies" pictures "$out/good.mp4"
	check 0 "" "a recording of 8 a second, for an old computer" fake few --codec mpeg4
	check 0 "^mpeg4,8/1,9[56]\$" "is a film of 8 a second, in MPEG-4" pictures "$out/few.mp4"
	check 0 "picture after sound" "that keeps time too" tests/film-measure.py "$out/few.mp4" 3 0.13
	check 0 "" "a part of the screen" fake good --crop 32x32
	check 0 "^32,32" "is all that the film has" shows "$out/good.mp4"
	check 1 "crop" "a part that is larger than the screen" fake good --crop 640x480
	check 0 "" "a guest that changes its screen's size as it boots" fake boot
	check 0 "boot" "has a chapter for the boot" chapters "$out/boot.mp4"
	check 0 "" "a film of one chapter" fake boot --from "the test" --to "the end"
	check 0 "^the test\$" "has that one's title" chapters "$out/boot.mp4"
	check 0 "^1\$" "and no other" sh -c "ffprobe -v error -show_entries chapter_tags=title -of csv=p=0 '$out/boot.mp4' | grep -c ."
	tests/film-fake.py "$out/later" later
	check 0 "" "two guests, side by side" film/join.py "$out/good" "$out/later" "$out/two.mp4"
	check 0 "changes" "whose screens change together" tests/film-together.py "$out/two.mp4"
	check 0 "picture after sound" "with their sound" tests/film-measure.py "$out/two.mp4" 3 0.1
	ffmpeg -v error -y -i "$out/two.mp4" "$out/two.wav"
	check 0 "right .* 880 Hz" "guest 1's on the left, guest 2's on the right" probes/sound/tones.py hear "$out/two.wav" 440 880 3
	check 0 "WARNING: guest 2: 10.0 s" "one of whom is a little slow" film/join.py "$out/good" "$out/slow" "$out/two.mp4"
	check 0 "^two.mp4\|two.mp4: " "a film that starts in the middle of a chapter" film/join.py --from 1.5 --to 11 "$out/good" "$out/two.mp4"
	check 0 "^0.0*,a start" "has that chapter first" ffprobe -v error -show_entries chapter=start_time:chapter_tags=title -of csv=p=0 "$out/two.mp4"
	check 0 "^-1[345]\." "a steady tone isn't as loud as it could be" loudness "$out/good.mp4"
	check 0 "" "unless it is asked for" fake good --gain 11
	check 0 "^-[1-4]\." "and then it is" loudness "$out/good.mp4"
	check 0 "waited for the rest" "sound_stops, past a short pause" tests/sound-stops.sh
}
guest() {
	tinycore/download.sh cache/tinycore || exit 1
	check 0 "the guest kept up" "a real guest, filmed" env SOUNDS=3 film/example.sh "$out/notes.mp4" cache/tinycore/vmlinuz cache/tinycore/core.gz
	check 0 "picture after sound" "in its film, they change together" tests/film-measure.py "$out/notes.mp4" 3 0.3
}
hands() {
	tinycore/download.sh cache/tinycore || exit 1
	cp -R tests/probes/hands "$out/hands"
	tinycore/extensions.sh "$out/hands/ext" Xvesa aterm || exit 1
	check 0 "^fast: abcXYZ019 .*()" "keys, and a pointer that hides" env PICTURES="$out" boot/qemu.sh \
		-m pentium3-128mb -w tests/hands.sh cache/tinycore/vmlinuz cache/tinycore/core.gz "$out/hands"
	# Hidden, the pointer leaves the middle of the screen as black as the rest.
	# shellcheck disable=SC2317 # check calls it
	middle() { ffmpeg -v error -i "$out/$1.png" -vf "crop=40:40:300:220,format=gray" -f rawvideo - | tr -d '\000' | wc -c; }
	check 0 "^0$" "the pointer left the middle" middle hidden
	check 0 "^[1-9]" "where it was before" middle pointer
}

[ $# -gt 0 ] || set -- join guest hands
for part; do
	case $part in
	join | guest | hands) $part ;;
	*) echo "film.sh: no part $part" >&2; exit 1 ;;
	esac
done
results
