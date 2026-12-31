#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""Make a film, with its sound, from what film/record.py recorded.

usage: film/join.py [options] RESULTS... FILM.mp4
  RESULTS         a guest's results (boot/qemu.sh -d): film/ in it holds the
                  pictures and their times, audio.wav the sound. With
                  several guests, the film shows them side by side, in step,
                  and each one's sound comes from the side where its screen
                  is: guest 1 on the left, guest 2 on the right
  --from WHERE    start there, and
  --to WHERE      stop there: seconds, or a part of a chapter's title
  --crop SIZE     keep a part of the screen: WIDTHxHEIGHT from its middle,
                  where a window is when no window manager places it, or
                  WIDTHxHEIGHT+X+Y from a point, as X writes it
  --codec CODEC   h264, or mpeg4 for a player on an old computer: about a
                  third of the work to show, and a file several times
                  larger
  --sounds N      warn unless there are N sounds with silence between them,
                  in the film of one guest
  --gain DB       make the sound louder by DB decibels. Without it, the
                  loudest moment is brought to 1 dB under the maximum, or
                  the whole to -14 LUFS, whichever is quieter

It prints when each sound started and stopped, and says so when the guest
didn't keep up. Needs ffmpeg, with libx264.

How a sound finds its place: sound.txt says "at 12.345 s, the file was
81,920 bytes long". A second of sound is 176,400 bytes (44,100 samples, 2
sides, 2 bytes), so those bytes last 0.464 s, and the sound began at
11.881 s. Every line gives such a beginning:

- As long as the sound goes on, it stays the same.
- After a pause it jumps, by the length of the pause.
- When the guest is a little too slow to feed its card, it creeps up. When
  it is much too slow, the card runs dry and stops until there is enough
  again: that looks like a short pause, and only you know if one was meant.

The look at the file can come late, never early. So a line's beginning is
corrected to the smallest one that follows it.
"""
import argparse
import math
import os
import re
import struct
import subprocess
import sys
import tempfile
import wave

PAUSE = 0.15      # seconds: a longer jump is a pause, a shorter one is a guest that is late
LATE = 0.5        # seconds of lateness that deserve a warning
SHORT = 1.0       # seconds: a silence under this may be a card that ran dry
SILENT = -42.0    # decibels: a loudest moment under this is no sound worth making louder
TOP = -1.0        # decibels under the maximum, for the loudest moment
LOUD = -14.0      # LUFS, how loud people find the whole: YouTube turns down what is louder
MOST_GAIN = 30    # decibels
BRIEF = 1.5       # seconds: a chapter under this, right after the boot, is part of it
KEY = 10            # seconds from one whole picture to the next, at most: a player jumps to those
CODECS = {"h264": ["-c:v", "libx264", "-preset", "veryfast", "-crf", "23"],
          "mpeg4": ["-c:v", "mpeg4", "-q:v", "4"]}
SOUND = ["-c:a", "aac", "-b:a", "160k"]


def read_sound(path):
    """The samples of a WAV file and its format, whatever its header says of
    its length: QEMU fills that in when it ends, unless it is killed."""
    with open(path, "rb") as file:
        data = file.read()
    if len(data) < 44:
        return b"", 2, 44100
    if data[:4] != b"RIFF" or data[36:40] != b"data":
        sys.exit(f"join.py: {path} isn't a WAV file as QEMU writes them")
    channels, rate = struct.unpack("<HI", data[22:28])
    if struct.unpack("<H", data[34:36])[0] != 16:
        sys.exit(f"join.py: {path} isn't 16-bit")
    frame = 2 * channels
    return data[44:44 + (len(data) - 44) // frame * frame], channels, rate


def read_list(path):
    if not os.path.exists(path):
        return []
    with open(path, encoding="utf-8") as lines:
        return [(float(when), what.rstrip("\n")) for when, what in (line.split(" ", 1) for line in lines)]


def stretches(looks, total, rate):
    """Cut the sound where it paused.

    LOOKS is a list of (seconds, bytes of sound so far), TOTAL the bytes in
    all and RATE the bytes a second. Gives a list of [start in seconds,
    first byte, last byte, seconds of lateness].
    """
    # QEMU writes in blocks, and the end of the sound only as it stops: that
    # line tells when QEMU stopped, not when the sound did.
    if len(looks) > 1 and (looks[-1][1] + 44) % 4096:
        looks = looks[:-1]
    # Only the looks that found something new: in a silence, the file stays.
    looks = [look for i, look in enumerate(looks) if not i or look[1] > looks[i - 1][1]]
    if not looks:
        return []
    begins = [when - done / rate for when, done in looks]
    for i in range(len(begins) - 2, -1, -1):
        begins[i] = min(begins[i], begins[i + 1])
    found = [[begins[0], 0, 0, 0.0]]
    for i, (_, done) in enumerate(looks):
        if i and begins[i] - begins[i - 1] > PAUSE:
            first = looks[i - 1][1]
            found[-1][2] = first
            found.append([begins[i], first, first, 0.0])
        elif i:
            found[-1][3] += begins[i] - begins[i - 1]
        found[-1][2] = done
    found[-1][2] = total
    # From when the file would have begun to when this part of it did.
    return [[begin + first / rate, first, last, late] for begin, first, last, late in found]


def place(sound, parts, rate, frame, start, length):
    """The sound as long as the film, each part at its moment, silence between."""
    film = bytearray(round(length * rate / frame) * frame)
    for begin, first, last, _ in parts:
        at = round((begin - start) * rate / frame) * frame
        if at < 0:
            first, at = first - at, 0
        part = sound[first:last][:max(0, len(film) - at)]
        film[at:at + len(part)] = part
    return bytes(film)


class Recording:
    """One guest's: its pictures, its chapters and its sound."""

    def __init__(self, folder):
        self.folder, self.pictures = folder, f"{folder}/film"
        self.frames = read_list(f"{self.pictures}/frames.txt")
        if not self.frames:
            sys.exit(f"join.py: no pictures in {self.pictures}")
        self.chapters = read_list(f"{self.pictures}/chapters.txt")
        with open(f"{self.pictures}/began.txt", encoding="utf-8") as began:
            self.began = float(began.read())
        # A recording without rate.txt: how far apart its pictures are says it.
        gaps = sorted(b[0] - a[0] for a, b in zip(self.frames, self.frames[1:]))
        self.rate = max(1, round(1 / max(gaps[len(gaps) // 2], 0.01))) if gaps else 1
        if os.path.exists(f"{self.pictures}/rate.txt"):
            with open(f"{self.pictures}/rate.txt", encoding="utf-8") as rate:
                self.rate = float(rate.read())
        self.start, self.stop = 0.0, self.frames[-1][0]

    def moment(self, text, otherwise):
        """TEXT, seconds or a part of a chapter's title, as seconds."""
        try:
            return float(text)
        except ValueError:
            pass
        for when, title in self.chapters:
            if text.removeprefix("== ") in title:
                return max(when, 0.0)
        print(f'join.py: no chapter "{text}" in {self.folder}: the whole recording', file=sys.stderr)
        return otherwise

    def seen(self):
        """The pictures between the start and the stop: (when, name), when
        counted from the start."""
        return [(max(when, self.start) - self.start, name) for i, (when, name) in enumerate(self.frames)
                if when < self.stop and (i + 1 == len(self.frames) or self.frames[i + 1][0] > self.start)]

    def size(self):
        """The largest picture's width and height, made even: the film's
        colours are kept for two pixels at a time."""
        width = height = 0
        for name in {name for _, name in self.seen()}:
            with open(f"{self.pictures}/{name}", "rb") as picture:  # a PNG starts with its size
                size = struct.unpack(">II", picture.read(24)[16:])
            width, height = max(width, size[0]), max(height, size[1])
        return width + width % 2, height + height % 2

    def shown(self, path):
        """Write the list of the pictures for ffmpeg, each one shown until
        the next."""
        shown = self.seen()
        with open(path, "w", encoding="utf-8") as out:
            out.write("ffconcat version 1.0\n")
            for (when, name), after in zip(shown, [when for when, _ in shown[1:]] + [self.stop - self.start]):
                out.write(f"file '{os.path.abspath(self.pictures)}/{name}'\nduration {max(after - when, 0.001):.3f}\n")

    def titles(self, path):
        """Write the chapters, in the file that ffmpeg reads them from.

        The first one is the chapter that is going on when the film starts.
        With several guests that one began a moment before, since the film
        waits for the last guest.

        A film that starts with the boot has no title for it yet: "boot".
        It takes in the very short chapters after it, since the guest's
        first lines reach the serial console once a second, a few at once.
        """
        inside = [(when - self.start, title) for when, title in self.chapters if self.start < when < self.stop]
        before = [title for when, title in self.chapters if when <= self.start]
        if before:
            inside.insert(0, (0.0, before[-1]))
        if self.start == 0 and inside and inside[0][0] > 0:
            ends = [when for when, _ in inside[1:]] + [self.stop]
            while len(inside) > 1 and ends[0] - inside[0][0] < BRIEF:
                inside.pop(0)
                ends.pop(0)
            inside.insert(0, (0.0, "boot"))
        with open(path, "w", encoding="utf-8") as out:
            out.write(";FFMETADATA1\n")
            for (when, title), after in zip(inside, [when for when, _ in inside[1:]] + [self.stop - self.start]):
                for special in "\\=;#":
                    title = title.replace(special, "\\" + special)
                if after > when:
                    out.write(f"[CHAPTER]\nTIMEBASE=1/1000\nSTART={when * 1000:.0f}\nEND={after * 1000:.0f}\ntitle={title}\n")


def hear(recording, path, wanted=None, who=""):
    """Put the guest's sound in PATH, a WAV as long as the film, and say
    what there was."""
    start, length = recording.start, recording.stop - recording.start
    sound, channels, samples = (b"", 2, 44100)
    if os.path.exists(f"{recording.folder}/audio.wav"):
        sound, channels, samples = read_sound(f"{recording.folder}/audio.wav")
    frame, rate = 2 * channels, 2 * channels * samples
    looks = [(when, int(size) - 44) for when, size in read_list(f"{recording.pictures}/sound.txt") if int(size) > 44]
    parts = stretches(looks, len(sound), rate)
    if sound and not parts:
        sys.exit(f"join.py: {recording.pictures}/sound.txt doesn't say when the sound happened")
    late, before, short = 0.0, None, 0
    for begin, first, last, lateness in parts:
        end = begin + (last - first) / rate
        short += before is not None and begin - before < SHORT
        note = f", after {begin - before:.2f} s of silence" if before is not None else ""
        print(f"{who}sound from {begin - start:.2f} to {end - start:.2f} s{note}")
        late, before = late + lateness, end
    heard = len(sound) / rate
    if late > LATE:
        print(f"join.py: WARNING: {who}{heard:.1f} s of sound took {heard + late:.1f} s to play: the guest "
              "didn't keep up, and the sound drifts from the picture")
    elif wanted is not None and wanted != len(parts):
        print(f"join.py: WARNING: {len(parts)} sounds, not {wanted}: if there are too many, "
              "the guest didn't keep up")
    elif short and wanted is None:
        print(f"join.py: {who}{short} of the silences are under {SHORT:.0f} s: if none was meant, the guest didn't keep up")
    elif parts:
        print(f"{who}{heard:.2f} s of sound, {late:.2f} s late: the guest kept up")
    with wave.open(path, "wb") as out:
        out.setparams((channels, 2, samples, 0, "NONE", ""))
        out.writeframes(place(sound, parts, rate, frame, start, length))


def mix(sounds, path):
    """Put the sounds of several guests in one, each on its side. SOUNDS is
    a list of (WAV file, side), and a side goes from 0, the left, to 1.

    The sum of two loud sounds can be more than 16 bits hold, so it is
    written as floating point numbers.
    """
    inputs, steps = [], []
    for i, (name, side) in enumerate(sounds):
        inputs += ["-i", name]
        steps.append(f"[{i}:a]pan=mono|c0=0.5*c0+0.5*c1,pan=stereo|c0={1 - side:.3f}*c0|c1={side:.3f}*c0[{i}]")
    joined = "".join(f"[{i}]" for i in range(len(sounds)))
    ffmpeg(*inputs, "-filter_complex", f"{';'.join(steps)};{joined}amix=inputs={len(sounds)}:normalize=0[all]",
           "-map", "[all]", "-c:a", "pcm_f32le", path)


def level(path, gain):
    """How many decibels louder the sound in PATH should be: GAIN, if it is
    given. ffmpeg measures the loudest moment, and how loud the whole is
    without its silences: a long steady tone is much louder than music
    whose loudest moment is the same."""
    said = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128=peak=sample", "-f", "null", "-"],
                          stdin=subprocess.DEVNULL, capture_output=True, text=True, check=False).stderr
    whole, peak = re.findall(r"I: +(-?[\d.]+) LUFS", said), re.findall(r"Peak: +(-?[\d.]+|-inf) dBFS", said)
    if not whole or not peak:
        sys.exit(f"join.py: ffmpeg couldn't measure the sound:\n{said}")
    whole, peak = float(whole[-1]), float(peak[-1])
    if peak < SILENT:
        print("the film is silent")
        return gain or 0.0
    if gain is None:
        gain = min(TOP - peak, LOUD - whole, MOST_GAIN)
    print(f"the loudest moment is at {100 * 10 ** (peak / 20):.0f} % of the maximum, the whole at {whole:.0f} LUFS: {gain:+.1f} dB")
    return gain


def fitting(size, crop):
    """The filter that makes pictures of any size a film of one size, and
    that size. A screen changes size when it goes from text to graphics, so
    each picture is fitted into the largest."""
    width, height = size
    steps = [f"scale={width}:{height}:force_original_aspect_ratio=decrease,pad={width}:{height}:(ow-iw)/2:(oh-ih)/2"]
    if crop:
        match = re.fullmatch(r"(\d+)x(\d+)(?:\+(\d+)\+(\d+))?", crop)
        if not match:
            sys.exit(f'join.py: --crop is WIDTHxHEIGHT or WIDTHxHEIGHT+X+Y, not "{crop}"')
        wide, high = int(match[1]), int(match[2])
        left = int(match[3]) if match[3] else (width - wide) // 2
        top = int(match[4]) if match[4] else (height - high) // 2
        if not wide or not high or wide % 2 or high % 2:
            sys.exit(f"join.py: --crop {crop}: a film's width and height are even numbers")
        if left < 0 or top < 0 or left + wide > width or top + high > height:
            sys.exit(f"join.py: --crop {crop} doesn't fit in the screen, {width}x{height}")
        steps.append(f"crop={wide}:{high}:{left}:{top}")
        width, height = wide, high
    return ",".join(steps), (width, height)


def steady(rate):
    """The filter that gives a film RATE pictures a second, the last one held
    for as long as the film takes. A recording's pictures come a few
    milliseconds late or early, and players want them at equal distances."""
    return f"fps={rate:g},tpad=stop=-1:stop_mode=clone,format=yuv420p"


def compressed(codec, rate):
    """ffmpeg's options for the pictures of the finished film."""
    return [*CODECS[codec], "-g", str(max(1, round(KEY * rate)))]


def ffmpeg(*arguments):
    """Run ffmpeg quietly, or stop."""
    command = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *arguments]
    if subprocess.run(command, stdin=subprocess.DEVNULL, check=False).returncode:
        sys.exit(f"join.py: ffmpeg couldn't make {arguments[-1]}")


def one_guest(recording, options, work):
    """The film of one guest, with its sound."""
    hear(recording, f"{work}/sound.wav", options.sounds)
    gain = level(f"{work}/sound.wav", options.gain)
    fit, _ = fitting(recording.size(), options.crop)
    recording.shown(f"{work}/pictures.txt")
    recording.titles(f"{work}/titles.txt")
    ffmpeg("-f", "concat", "-safe", "0", "-i", f"{work}/pictures.txt", "-i", f"{work}/sound.wav", "-i", f"{work}/titles.txt",
           "-map", "0:v", "-map_chapters", "2", "-vf", f"{fit},{steady(recording.rate)}",
           *compressed(options.codec, recording.rate),
           "-map", "1:a", "-af", f"volume={gain:.2f}dB", *SOUND,
           "-t", f"{recording.stop - recording.start:.3f}", "-movflags", "+faststart", options.film)


def several_guests(recordings, options, work):
    """The film of several guests, side by side.

    One computer's clock timed them all, so they can be put in step. Each
    one is first made a film of its own, without loss, then these are laid
    out in rows. Two steps, because ffmpeg starts a graph of several inputs
    again when one of them changes size.
    """
    length = recordings[0].stop - recordings[0].start
    rate = max(recording.rate for recording in recordings)
    sizes = [recording.size() for recording in recordings]
    fit, (width, height) = fitting((max(w for w, _ in sizes), max(h for _, h in sizes)), options.crop)
    width, height = width + 8, height + 8  # a black line around each
    inputs, places, sounds, columns = [], [], [], math.ceil(math.sqrt(len(recordings)))
    for i, recording in enumerate(recordings):
        recording.shown(f"{work}/pictures-{i}.txt")
        ffmpeg("-f", "concat", "-safe", "0", "-i", f"{work}/pictures-{i}.txt",
               "-vf", f"{fit},pad={width}:{height}:4:4,{steady(rate)}", "-t", f"{length:.3f}",
               "-c:v", "libx264", "-preset", "ultrafast", "-qp", "0", f"{work}/guest-{i}.mkv")
        inputs += ["-i", f"{work}/guest-{i}.mkv"]
        places.append(f"{i % columns * width}_{i // columns * height}")
        if os.path.exists(f"{recording.folder}/audio.wav"):
            hear(recording, f"{work}/sound-{i}.wav", who=f"guest {i + 1}: ")
            sounds.append((f"{work}/sound-{i}.wav", i % columns / (columns - 1)))
    sound = []
    if sounds:
        mix(sounds, f"{work}/sound.wav")
        gain = level(f"{work}/sound.wav", options.gain)
        inputs += ["-i", f"{work}/sound.wav"]
        sound = ["-map", f"{len(recordings)}:a", "-af", f"volume={gain:.2f}dB", *SOUND]
    recordings[0].titles(f"{work}/titles.txt")
    ffmpeg(*inputs, "-i", f"{work}/titles.txt", "-map_chapters", str(len(inputs) // 2), "-filter_complex",
           "".join(f"[{i}:v]" for i in range(len(recordings))) +
           f"xstack=inputs={len(recordings)}:layout={'|'.join(places)}:fill=black,format=yuv420p[v]",
           "-map", "[v]", *compressed(options.codec, rate), *sound, "-t", f"{length:.3f}", "-movflags", "+faststart", options.film)


def main():
    options = argparse.ArgumentParser(usage=__doc__)
    options.add_argument("results", nargs="+")
    options.add_argument("film")
    options.add_argument("--from", dest="start")
    options.add_argument("--to", dest="stop")
    options.add_argument("--crop")
    options.add_argument("--codec", choices=CODECS, default="h264")
    options.add_argument("--sounds", type=int)
    options.add_argument("--gain", type=float)
    options = options.parse_args()

    recordings = [Recording(folder) for folder in options.results]
    for recording in recordings:
        if options.start is not None:
            recording.start = recording.moment(options.start, recording.start)
        if options.stop is not None:
            recording.stop = recording.moment(options.stop, recording.stop)
    # In step: from when the last one starts to when the first one stops.
    start = max(recording.began + recording.start for recording in recordings)
    stop = min(recording.began + recording.stop for recording in recordings)
    if stop <= start:
        sys.exit("join.py: nothing to show between the start and the end")
    # Rounded to the millisecond, as record.py writes times: a sum like
    # 100 + 4.7 - 100 isn't quite 4.7, and a chapter that starts exactly
    # where the film starts or stops would land on the wrong side.
    for recording in recordings:
        recording.start, recording.stop = round(start - recording.began, 3), round(stop - recording.began, 3)

    with tempfile.TemporaryDirectory() as work:
        if len(recordings) == 1:
            one_guest(recordings[0], options, work)
        else:
            several_guests(recordings, options, work)
    print(f"{options.film}: {stop - start:.1f} s")


if __name__ == "__main__":
    main()
