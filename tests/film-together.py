#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""In a film of two guests side by side, do both screens change together?

For guests that turn white at the same moments (tests/film-fake.py's "good"
and "later"): look at the middle of each half, in every picture.

usage: tests/film-together.py FILM.mp4
"""
import subprocess
import sys


def main():
    # Two points wide and one high: each is the average of a screen.
    points = subprocess.run(["ffmpeg", "-v", "error", "-i", sys.argv[1], "-vf", "scale=2:1:flags=area,format=gray",
                             "-f", "rawvideo", "-"], check=True, capture_output=True).stdout
    screens = [[value > 100 for value in points[side::2]] for side in (0, 1)]
    apart = sum(left != right for left, right in zip(*screens))
    changes = sum(a != b for a, b in zip(screens[0], screens[0][1:]))
    print(f"{len(screens[0])} pictures, {changes} changes, {apart} where the screens differ")
    # A change can fall one or two pictures (0.08 s) apart: the guests'
    # pictures weren't taken at the same moments.
    sys.exit(changes < 4 or apart > 3 * changes)


if __name__ == "__main__":
    main()
