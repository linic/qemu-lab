#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""Film a guest: its screen, and when its sound happened.

Runs beside the guest (boot/qemu.sh -w), until QEMU ends. film/film.sh
starts it; film/join.py makes the film from what it leaves.

usage: film/record.py
From the environment:
  LAB_RUN, LAB_OUT  the folders that boot/qemu.sh gives
  FPS               pictures a second to ask for (12)

$LAB_OUT/film/ then holds:
  frame-NNNNNN.png  the screen
  frames.txt        "SECONDS FILE": when each picture was taken
  sound.txt         "SECONDS BYTES": how long $LAB_OUT/audio.wav was, each
                    time it had grown
  chapters.txt      "SECONDS TITLE": when a line "== TITLE" came on the
                    serial console, or from film/hands.sh's "chapter"
  rate.txt          FPS, for join.py: a film has as many pictures a second
                    as were asked for
  began.txt         when the first picture was taken, on this computer's
                    clock: it puts the films of several guests in step

Every other time is counted from the first picture.

Why sound.txt: QEMU only writes while the guest's card plays. A minute of
silence between two sounds leaves nothing in audio.wav. But the file grows
at the speed of the sound, so its length and the clock, noted together,
say when each part of it was played.
"""
import os
import shutil
import sys
import time

LOOK = 0.005  # seconds between two looks at the sound file


class Titles:
    """The "== TITLE" lines of a growing text file."""

    def __init__(self, path):
        self.path, self.file, self.rest = path, None, b""

    def new(self):
        if self.file is None:
            try:
                self.file = open(self.path, "rb")
            except FileNotFoundError:
                return []
        lines = (self.rest + self.file.read()).split(b"\n")
        self.rest = lines.pop()  # a line that isn't finished yet
        return [line[3:].decode("utf-8", "replace").strip() for line in lines if line.startswith(b"== ")]


def main():
    if len(sys.argv) != 1:
        sys.exit(__doc__)
    folder, sound = os.environ["LAB_OUT"] + "/film", os.environ["LAB_OUT"] + "/audio.wav"
    run, rate = os.environ["LAB_RUN"], float(os.environ.get("FPS") or 12)
    period = 1 / rate
    if os.path.exists(f"{folder}/frames.txt"):  # an earlier film's
        shutil.rmtree(folder)
    os.makedirs(folder, exist_ok=True)

    frames, sounds, chapters = [], [], []
    texts = [Titles(f"{run}/serial.log"), Titles(f"{run}/chapters")]
    # Read and write: opening a named pipe only to write would wait for a
    # QEMU that may have failed to start.
    monitor = os.open(f"{run}/monitor.in", os.O_RDWR)
    size, next_frame = 0, time.monotonic()
    while not os.path.exists(f"{run}/stopped"):
        if os.path.exists(sound):
            length = os.stat(sound).st_size
            if length != size:
                size = length
                sounds.append((time.monotonic(), size))
        now = time.monotonic()
        if now >= next_frame:
            name = f"frame-{len(frames) + 1:06}.png"
            os.write(monitor, f"screendump {folder}/{name} -f png\n".encode())
            frames.append((now, name))
            next_frame = max(next_frame + period, now)
            for text in texts:
                chapters += [(now, title) for title in text.new()]
        time.sleep(LOOK)

    # QEMU may have ended before it took the last pictures.
    def whole(name):
        try:
            with open(f"{folder}/{name}", "rb") as picture:
                return picture.read()[-8:-4] == b"IEND"
        except FileNotFoundError:
            return False
    frames = [frame for frame in frames if whole(frame[1])]
    if not frames:
        # The monitor's last answer says why: a QEMU built without PNG, say.
        with open(f"{run}/monitor.log", encoding="utf-8", errors="replace") as log:
            said = [line.strip() for line in log if line.startswith("Error")]
        sys.exit(f"record.py: QEMU took no picture. {said[-1] if said else ''}")
    zero = frames[0][0]
    for name, rows in (("frames", frames), ("sound", sounds), ("chapters", chapters)):
        with open(f"{folder}/{name}.txt", "w", encoding="utf-8") as out:
            out.writelines(f"{when - zero:.3f} {what}\n" for when, what in rows)
    with open(f"{folder}/began.txt", "w", encoding="utf-8") as out:
        out.write(f"{zero:.3f}\n")
    with open(f"{folder}/rate.txt", "w", encoding="utf-8") as out:
        out.write(f"{rate:g}\n")
    length = frames[-1][0] - zero
    print(f"record.py: {len(frames)} pictures in {length:.1f} s, {len(frames) / max(length, 1):.1f} a second")


if __name__ == "__main__":
    main()
