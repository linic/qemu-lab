#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: 2026 linic <linic@hotmail.ca>

# Did it make a sound? Says how long a WAV file is, how much of it isn't
# silent, and how loud it gets. For a guest booted with a sound card
# (boot/qemu.sh -p), whose folder then has an audio.wav. film/film.sh says
# more about a film: when each sound starts, and if a slow guest cut it.
#
# usage: film/heard.sh [--min-seconds S | --silent] [--threshold N] FILE
#
# It looks at 10 ms at a time: they sound when one of their samples, in any
# channel, is further from 0 than N. That's 256 of 32768 by default, about
# -42 dB; samples of 8 bits are scaled to 16. The exit status is 1 if less
# than S seconds sound (by default: nothing at all). With --silent, it is 1 if
# anything sounds: for a guest that mustn't play, or that mustn't hear.
#
# QEMU writes the sizes in the file's header when it stops. If it was killed
# they're 0, and the data is taken to go on to the end of the file.
#
# Needs od and awk, nothing else.

set -eu
die() { echo "heard.sh: $*" >&2; exit 1; }
usage="usage: film/heard.sh [--min-seconds S | --silent] [--threshold N] FILE"
min_seconds=0
threshold=256
silent=no
while [ $# -gt 1 ]; do
  case $1 in
    --min-seconds)
      printf '%s\n' "$2" | grep -qE '^[0-9]+(\.[0-9]+)?$' || die "--min-seconds '$2': a number of seconds."
      min_seconds=$2
      shift 2 ;;
    --threshold)
      printf '%s\n' "$2" | grep -qE '^[0-9]+$' || die "--threshold '$2': a whole number, 0 to 32767."
      threshold=$2
      shift 2 ;;
    --silent)
      silent=yes
      shift ;;
    *) die "$usage" ;;
  esac
done
[ $# -eq 1 ] || die "$usage"
file=$1
[ -f "$file" ] || die "$file: no such file. Did the guest have a sound card, and play something?"
size=$(wc -c < "$file" | tr -d ' ')
[ "$size" -ge 12 ] || die "$file: $size byte(s), too short for a WAV."

# The chunks before the data, read from the first 4 KB: "RIFF", size,
# "WAVE", then (ID, size, bytes) for each, "fmt " and "data" among
# them. Prints "CHANNELS RATE BITS OFFSET DATA_SIZE", or an error.
header=$(od -An -v -tu1 -N 4096 "$file" | awk -v filesize="$size" '
  { for (i = 1; i <= NF; i++) b[n++] = $i }
  function le(at, count,   v, k) { v = 0; for (k = count - 1; k >= 0; k--) v = v * 256 + b[at + k]; return v }
  function id(at) { return sprintf("%c%c%c%c", b[at], b[at + 1], b[at + 2], b[at + 3]) }
  END {
    if (n < 12 || id(0) != "RIFF" || id(8) != "WAVE") { print "error: not a RIFF WAVE file"; exit }
    at = 12
    while (at + 8 <= n) {
      chunk = id(at); length_ = le(at + 4, 4)
      if (chunk == "fmt ") {
        format = le(at + 8, 2); channels = le(at + 10, 2); rate = le(at + 12, 4); bits = le(at + 22, 2)
      } else if (chunk == "data") {
        offset = at + 8
        if (length_ == 0 || offset + length_ > filesize) length_ = filesize - offset
        break
      }
      at += 8 + length_ + length_ % 2
    }
    if (offset == "") { print "error: no data chunk in its first 4 KB"; exit }
    if (format != 1 && format != 65534) { print "error: not PCM (format " format ")"; exit }
    if (bits != 8 && bits != 16) { print "error: " bits "-bit samples; this reads 8 or 16"; exit }
    if (channels < 1 || rate < 1) { print "error: " channels " channel(s) at " rate " Hz"; exit }
    print channels, rate, bits, offset, length_
  }')
case $header in
  error:*) die "$file: ${header#error: }." ;;
esac
# shellcheck disable=SC2086 # five numbers
set -- $header
channels=$1
rate=$2
bits=$3
offset=$4
data_size=$5

# Each sample as a number, then the 10 ms windows. od reads signed
# 16-bit samples in this machine's byte order: little-endian, as WAV's
# are, on x86 and ARM.
if [ "$bits" -eq 16 ]; then
  od_type=d2
else
  od_type=u1
fi
tail -c +"$((offset + 1))" "$file" | head -c "$data_size" | od -An -v -t "$od_type" | awk \
  -v channels="$channels" -v rate="$rate" -v bits="$bits" -v threshold="$threshold" \
  -v min_seconds="$min_seconds" -v silent="$silent" -v name="$file" '
  BEGIN { window = int(rate / 100) * channels; if (window < 1) window = 1 }
  {
    for (i = 1; i <= NF; i++) {
      v = $i
      if (bits == 8) v = (v - 128) * 256
      if (v < 0) v = -v
      if (v > peak) peak = v
      if (v > threshold) loud = 1
      if (++count % window == 0) { windows++; if (loud) sounding++; loud = 0 }
    }
  }
  END {
    if (count % window != 0) { windows++; if (loud) sounding++ }
    seconds = count / channels / rate
    printf "%s: %.2f s, %d Hz, %d channel(s), %d-bit; sound in %.2f s of it (10 ms windows above %d); peak %d (%.0f%% of full scale)\n", \
      name, seconds, rate, channels, bits, sounding / 100, threshold, peak, peak * 100 / 32768
    if (silent == "yes") {
      if (sounding == 0) exit 0
      print name ": not silent." > "/dev/stderr"; exit 1
    }
    if (sounding == 0) { print name ": silent." > "/dev/stderr"; exit 1 }
    if (sounding / 100 < min_seconds) { printf "%s: less than %s s of sound.\n", name, min_seconds > "/dev/stderr"; exit 1 }
  }'
