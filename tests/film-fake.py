#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""Write a recording that film/record.py could have made, with no guest.

film/join.py's arithmetic can then be tested in seconds, and with faults
that a real guest wouldn't make on demand.

usage: tests/film-fake.py DIR KIND
  good    three sounds with silences between them, the screen white while
          each one plays
  coarse  the same, but the sound's file was looked at 12 times a second,
          often late, and not every 5 ms, and every look is in the list
  slow    one sound of 10 s, from a guest that needed 11 s to play it
  dry     one sound of 4 s, from a guest whose card ran dry four times
  mute    no sound at all
  later   what "good" shows, on another guest whose recording began 0.7 s
          later: the same moment is 0.7 s less on its clock. It plays an
          octave higher
  few     what "good" shows, in a recording that says 8 pictures a second
  boot    a boot: text of one size, then graphics of another, and chapters
          that come in a rush after it. "the test" and "the end" are at
          times that a sum and a subtraction change a little: 100 + 4.7 - 100
"""
import array
import math
import os
import random
import struct
import sys
import zlib

RATE, FRAME = 44100, 4
BLOCK = 4096                  # QEMU's file grows by this much at a time
SOUNDS = [(1.0, 1.5), (4.2, 0.7), (9.0, 2.0)]   # begins, lasts
LENGTH = 12.0


def png(path, grey, width=64, height=48):
    """A picture, all of it the same grey."""
    def chunk(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))
    rows = (b"\0" + bytes([grey]) * width) * height
    with open(path, "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0))
                  + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


def main():
    results, kind = sys.argv[1:]
    folder = f"{results}/film"
    os.makedirs(folder, exist_ok=True)
    random.seed(1)
    sounds = {"slow": [(1.0, 10.0)], "dry": [(1 + 1.3 * i, 0.8) for i in range(5)], "mute": []}.get(kind, SOUNDS)
    speed = 10 / 11 if kind == "slow" else 1.0
    shift, pitch = (0.7, 880) if kind == "later" else (0.0, 440)
    with open(f"{folder}/began.txt", "w", encoding="utf-8") as out:
        out.write(f"{100 + shift:.3f}\n")
    rate = 8 if kind == "few" else 12
    if kind == "few":  # the others leave join.py to its own number
        with open(f"{folder}/rate.txt", "w", encoding="utf-8") as out:
            out.write(f"{rate}\n")
    with open(f"{folder}/frames.txt", "w", encoding="utf-8") as out:
        for i in range(int(LENGTH * rate)):
            when, name = i / rate, f"frame-{i + 1:06}.png"
            size = (72, 40) if kind == "boot" and when < 3 else (64, 48)
            png(f"{folder}/{name}", 255 if any(0 <= when + shift - begin < lasts for begin, lasts in sounds) else 0, *size)
            out.write(f"{when:.3f} {name}\n")
    with open(f"{folder}/chapters.txt", "w", encoding="utf-8") as out:
        if kind == "boot":
            out.write("3.000 machine\n3.500 loaded\n4.700 the test\n9.900 the end\n")
        else:
            out.write(f"0.000 a start\n{8 - shift:.3f} the = third; one\n")
    if not sounds or kind == "boot":
        return

    # What the file would hold at every millisecond, then the looks at it.
    samples = array.array("h")
    looks, size, last_look = [], 0, -1.0
    for ms in range(int(LENGTH * 1000)):
        when = ms / 1000 + shift
        for begin, lasts in sounds:
            if begin <= when < begin + lasts / speed:
                for _ in range(round((when + 0.001 - begin) * speed * RATE) - round((when - begin) * speed * RATE)):
                    value = int(8000 * math.sin(len(samples) / 2 * 2 * math.pi * pitch / RATE))
                    samples += array.array("h", [value, value])
        written = (len(samples) * 2 + 44) // BLOCK * BLOCK
        if when - last_look >= (random.uniform(0.083, 0.14) if kind == "coarse" else 0.005):
            last_look = when
            if written != size or kind == "coarse":
                size = written
                looks.append((when - shift, size))
    looks.append((LENGTH + 0.5, len(samples) * 2 + 44))   # QEMU ends
    with open(f"{folder}/sound.txt", "w", encoding="utf-8") as out:
        out.writelines(f"{when:.3f} {size}\n" for when, size in looks)
    if sys.byteorder == "big":
        samples.byteswap()
    with open(f"{results}/audio.wav", "wb") as out:    # sizes of 0: a QEMU that was killed
        out.write(b"RIFF\0\0\0\0WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, 2, RATE, RATE * FRAME, FRAME, 16)
                  + b"data\0\0\0\0" + samples.tobytes())


if __name__ == "__main__":
    main()
