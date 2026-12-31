#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""Do the picture and the sound of a film change together?

For a film whose screen turns white while a sound plays: find when each
one starts, in the film itself, and compare.

usage: tests/film-measure.py FILM.mp4 HOW_MANY MOST_SECONDS_APART
"""
import array
import subprocess
import sys

RATE = 8000
FINE = 100           # looks a second at the picture, however many the film has


def decode(film, *options):
    return subprocess.run(["ffmpeg", "-v", "error", "-i", film, *options, "-"],
                          check=True, capture_output=True).stdout


def starts(loud, every, quiet=0.2):
    """When LOUD, a list of yes and no EVERY so many seconds, turns to yes
    after at least QUIET seconds of no."""
    found, last = [], -1e9
    for i, yes in enumerate(loud):
        if yes:
            if i * every - last > quiet:
                found.append(i * every)
            last = i * every
    return found


def main():
    film, many, most = sys.argv[1], int(sys.argv[2]), float(sys.argv[3])
    # Each picture shrunk to one grey point.
    grey = decode(film, "-map", "0:v", "-vf", f"fps={FINE},scale=1:1:flags=area,format=gray", "-f", "rawvideo")
    white = starts([point > 100 for point in grey], 1 / FINE)
    sound = array.array("h", decode(film, "-map", "0:a", "-ac", "1", "-ar", str(RATE), "-f", "s16le"))
    step = RATE // 100
    heard = starts([max(sound[i:i + step]) > 3000 for i in range(0, len(sound), step)], step / RATE)
    print("white from", " ".join(f"{when:.2f}" for when in white))
    print("sound from", " ".join(f"{when:.2f}" for when in heard))
    if len(white) != many or len(heard) != many:
        sys.exit(f"wanted {many} of each")
    apart = [a - b for a, b in zip(white, heard)]
    print("picture after sound:", " ".join(f"{when:+.2f}" for when in apart), "s")
    if max(map(abs, apart)) > most:
        sys.exit(f"more than {most} s apart")


if __name__ == "__main__":
    main()
