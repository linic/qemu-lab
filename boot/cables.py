#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""Record what a guest plays into its cable, until it is told to stop.

usage: boot/cables.py CABLE FILE.wav      (boot/qemu.sh -c starts it)

The file is like the one that QEMU's "wav" output writes: it grows while
the guest plays, and stays as it is while the guest is silent. So all that
reads such a file, the films included, works with cables too.

A cable gives samples all the time: zeros, when nobody plays. They are left
out from the moment when they have lasted longer than PAUSE. A shorter
silence is written once the sound goes on. That is late, but film/join.py
finds a sound's place from the looks that weren't.

Needs parec (pulseaudio-utils).
"""
import signal
import struct
import subprocess
import sys

RATE, FRAME = 48000, 4        # 16 bits, two sides
PAUSE = 0.15                  # seconds: film/join.py's
READ = RATE * FRAME // 50     # 20 ms


def header(size):
    """What comes before SIZE bytes of samples: 44 bytes, as QEMU writes."""
    return (b"RIFF" + struct.pack("<I", 36 + size) + b"WAVEfmt "
            + struct.pack("<IHHIIHH", 16, 1, 2, RATE, RATE * FRAME, FRAME, 16) + b"data" + struct.pack("<I", size))


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    cable, path = sys.argv[1:]
    # Without --latency-msec, the samples come in large pieces, up to 2
    # seconds after they were played.
    parec = subprocess.Popen(["parec", "-d", f"{cable}.monitor", "--raw", "--format=s16le", f"--rate={RATE}",
                              "--channels=2", "--latency-msec=20"], stdout=subprocess.PIPE)
    # Told to stop, end parec: the loop below then comes to its end.
    signal.signal(signal.SIGTERM, lambda *_: parec.terminate())
    signal.signal(signal.SIGINT, lambda *_: parec.terminate())

    size, rest, silence, pause = 0, b"", b"", True
    with open(path, "wb", buffering=0) as out:
        while data := parec.stdout.read1(READ):
            if not out.tell():    # sound comes: whoever waits for the file can go on
                out.write(header(0))
            data = rest + data
            whole = len(data) // FRAME * FRAME
            data, rest = data[:whole], data[whole:]
            if data.count(0) == len(data):
                if not pause:
                    silence += data
                    if len(silence) > PAUSE * RATE * FRAME:
                        silence, pause = b"", True
                continue
            out.write(silence + data)
            size += len(silence + data)
            silence, pause = b"", False
        if not out.tell():
            sys.exit(f"cables.py: nothing came from {cable}")
        out.seek(0)
        out.write(header(size))


if __name__ == "__main__":
    main()
