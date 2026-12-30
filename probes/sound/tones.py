#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""Make test tones, and recognise them afterwards.

A sound test can't listen, but it can measure. The tones have another
pitch on each side, so a run shows at once whether anything played, at
the right speed, with left and right in their places.

usage: tones.py make FILE.wav RATE [SECONDS]
         440 Hz on the left and 880 Hz on the right, at RATE samples a second
       tones.py hear FILE.wav [LEFT_HZ RIGHT_HZ SECONDS]
         print the pitch on each side, and from when to when; with the
         rest, exit with 1 unless each side has held its pitch for SECONDS
         in all. A mono file is compared with LEFT_HZ
       tones.py whole FILE.wav LEFT_HZ RIGHT_HZ
         is each side one unbroken tone, from its first sound to its last?
         Print where it breaks, and exit with 1 if it does
"""
import math
import struct
import sys
import wave

LEFT, RIGHT = 440, 880
LOUDNESS = 16000       # out of 32767
SILENCE = 1500         # quieter than this counts as nothing
BREAK = 300            # how far off the next sample may be: rounding is 2 at most
WINDOW = 0.25          # seconds measured at a time
TOLERANCE = 0.02       # 2 %: a third of a semitone


def make(path, rate, seconds):
    with wave.open(path, "wb") as out:
        out.setnchannels(2)
        out.setsampwidth(2)
        out.setframerate(rate)
        for i in range(int(rate * seconds)):
            angle = 2 * math.pi * i / rate
            out.writeframesraw(struct.pack(
                "<hh", int(LOUDNESS * math.sin(LEFT * angle)), int(LOUDNESS * math.sin(RIGHT * angle))))


def pitch(samples, rate):
    """The pitch of a pure tone: count the times it rises through zero.

    From the first such time to the last there are COUNT - 1 whole waves,
    which is more exact than dividing by the length of the window.
    """
    if max(samples, default=0) < SILENCE:
        return None
    rises = [i for i in range(1, len(samples)) if samples[i - 1] < 0 <= samples[i]]
    if len(rises) < 2:
        return None
    return (len(rises) - 1) * rate / (rises[-1] - rises[0])


def read(path):
    """The sides of a WAV file, as lists of samples, and its rate."""
    with wave.open(path, "rb") as sound:
        channels, rate = sound.getnchannels(), sound.getframerate()
        if sound.getsampwidth() != 2:
            sys.exit(f"{path}: not 16-bit")
        raw = sound.readframes(sound.getnframes())
    raw = raw[:len(raw) // 2 * 2]
    samples = struct.unpack(f"<{len(raw) // 2}h", raw)
    return [samples[side::channels] for side in range(channels)], rate


def hear(path, wanted, seconds):
    sides, rate = read(path)
    step = int(rate * WINDOW)
    names = ["left", "right"] if len(sides) == 2 else ["mono"]
    good = True
    for side, name in enumerate(names):
        held, last, started = 0.0, "nothing yet", 0.0
        for start in range(0, len(sides[side]) - step + 1, step):
            heard = pitch(sides[side][start:start + step], rate)
            text = "silence" if heard is None else f"{heard:.0f} Hz"
            if text != last:
                if last != "nothing yet":
                    print(f"{name:5} {started:6.2f} to {start / rate:6.2f} s: {last}")
                last, started = text, start / rate
            if wanted and heard and abs(heard - wanted[side]) <= wanted[side] * TOLERANCE:
                held += WINDOW
        print(f"{name:5} {started:6.2f} to {len(sides[side]) / rate:6.2f} s: {last}")
        if wanted and held < seconds:
            print(f"{name:5} held {wanted[side]:.0f} Hz for {held} s, not {seconds} s")
            good = False
    return good


def breaks(samples, rate, hz):
    """When a tone breaks: a piece missing, a hole, or a piece twice.

    In a pure tone, any two neighbours of a sample add up to that sample
    times 2 cos(angle from one sample to the next). Where the tone breaks,
    they don't.
    """
    loud = [i for i, sample in enumerate(samples) if abs(sample) > SILENCE]
    if not loud:
        return None
    edge = rate // 100     # where the tone starts and ends isn't a break
    factor = 2 * math.cos(2 * math.pi * hz / rate)
    found = []
    for i in range(loud[0] + edge, loud[-1] - edge):
        if abs(samples[i - 1] + samples[i + 1] - factor * samples[i]) > BREAK:
            if not found or i - found[-1] > edge:
                found.append(i)
    return [i / rate for i in found]


def whole(path, wanted):
    sides, rate = read(path)
    good = True
    for side, hz in zip(sides, wanted):
        found = breaks(side, rate, hz)
        if found is None:
            print(f"{hz:.0f} Hz: only silence")
        elif found:
            print(f"{hz:.0f} Hz: {len(found)} breaks, at " + ", ".join(f"{at:.2f}" for at in found) + " s")
        else:
            print(f"{hz:.0f} Hz: unbroken")
        good = good and found == []
    return good


def main():
    if len(sys.argv) >= 4 and sys.argv[1] == "make":
        make(sys.argv[2], int(sys.argv[3]), float(sys.argv[4]) if len(sys.argv) > 4 else 2)
    elif len(sys.argv) in (3, 6) and sys.argv[1] == "hear":
        numbers = [float(number) for number in sys.argv[3:]]
        if not hear(sys.argv[2], numbers[:2], numbers[2] if numbers else 0):
            sys.exit(1)
    elif len(sys.argv) == 5 and sys.argv[1] == "whole":
        if not whole(sys.argv[2], [float(hz) for hz in sys.argv[3:]]):
            sys.exit(1)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
