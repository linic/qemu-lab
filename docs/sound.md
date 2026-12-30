# Sound, without ears

QEMU can write what a guest plays into a WAV file, or play it into another
guest. The host then measures the pitch. The test tone is 440 Hz on the
left and 880 Hz on the right, so one number tells whether it played, at the
right speed, with the sides in their places.

## One guest and its card

`probes/sound/card.sh ac97` plays on an Intel AC97, which every QEMU has and
most Linux kernels drive. The guest plays with `aplay -D hw:0`, the card
itself. `default` or `plughw` would convert a rate that the card refuses,
and hide it.

QEMU writes to the file only while the card plays. So pauses are missing
from it, and the file's length says nothing about time. docs/film.md shows
how to put them back.

## The ThinkPad 560Z's chip

The 560Z has a Crystal CS4237B on the ISA bus. QEMU has a close relative,
the CS4231A. `hardware/cs4237b/` turns one into the other:

- **A patch for QEMU 8.2.2** adds the registers that tell the family's chips
  apart and set their sample rate. `build-qemu.sh` builds that QEMU beside
  yours.
- **An ACPI table** announces the chip. On the laptop, the BIOS does that
  through Plug and Play. QEMU has no such BIOS, but Linux also asks ACPI.

`probes/sound/card.sh cs4237b` uses both. With seven sample rates:

| Rate | tcl-core-560z 6.18.24.17.1, patched `snd-cs4236` | Linux 6.18.71, `snd-cs4237b` |
|---|---|---|
| 8,000 | refused | plays |
| 11,025 | plays | plays |
| 16,000 | refused | plays |
| 22,050 | plays | plays |
| 32,000 | refused | plays |
| 44,100 | plays | plays |
| 48,000 | plays | plays |

"Refused" is `aplay` stopping with ``set_params: Assertion `err >= 0'
failed``. The chip makes 16,000 out of its clock as 16,006, the older
driver says so, and `aplay` finds no whole number near enough. `snd-cs4237b`
offers the usual rates by name.

What this can't show: how it sounds, how loud, and what the real chip does
where the patch only pretends. It has shown that a driver finds the chip,
sets a rate, and gets interrupts. A 560Z has the last word.

QEMU can't record from this card. For recording, use the AC97.

## A guest that records

QEMU's `wav` output has no input at all. A guest that records from it waits
forever, or gets an error. So `boot/qemu.sh -c` gives the guest a card joined by
cables, through a PulseAudio started for the test (`boot/cables.sh`). It
knows nothing of this computer's sound cards.

- **A guest alone hears itself.** That tests a program that records: play a
  known file, record it, compare.
- **Each of two guests hears the other**, and not itself: `boot/peers.sh 2
  OUT_DIR -c ...`. That is how to test a program that talks through sound
  cards. `probes/sound/pair.sh` is the smallest example.

In a repository's Makefile, it's `QEMU_AUDIO = cables`, or
`QEMU_PEERS_AUDIO = cables` when only the test with several guests needs it.

What each guest played is in its results, in `audio.wav`, as with `-p`:
silences are left out there too. `film/heard.sh --silent` succeeds only on
silence, for a guest that mustn't play or mustn't hear.

A cable carries every sample as it was. It has no noise, no echo and no
room, so it says nothing about a microphone or a telephone.

A cable is late, though: it holds back 0.1 to 0.2 s of sound. That is what lets
QEMU stop for a moment, or run on a slow computer, with nothing lost
(`cables_audio` in `boot/cables.sh`). A program that waits for an answer has to
allow for it, there and back.

When a guest hears damaged sound, compare the two ends. `audio.wav` of the
guest that played is what went into the cable. If that is good, the sound was
lost on its way into the guest that recorded: QEMU was stopped for longer than
the cable can wait. Try with less running on the computer.

## The mixer

`extensions/guest/tcz-sound.sh` is on the disk of every test of an
extension:

    . /mnt/sda/tcz-sound.sh
    tcz_sound_ready || exit 1
    aplay -q -D "$TCZ_SOUND" /mnt/sda/test/tone.wav

`tcz_sound_ready` waits for the card and turns it up, to play and to record.
It takes care of four things that cost time to find:

- **Tiny Core starts with the card muted.**
- **The card is listed before it can be opened.** The function waits until
  `amixer` gets an answer.
- **Capture has to be at 100 %.** QEMU takes the capture level for a volume,
  and what the driver calls 0 dB records silence.
- **The recording source is ignored.** Mic and Line give the same sound.

It sets PCM to 100 % too, where `amixer` says "+12 dB". A real AC97 makes
the sound louder there, and distorts a loud program. QEMU's doesn't: 100 % is
the sound as it is, and everything under it is quieter. A tone with a peak of
32,000 came out like this:

| PCM | `amixer` says | Peak in `audio.wav` |
|---|---|---|
| 100 % | +12 dB | 31,998 |
| 74 % | 0 dB | 23,842 |
| 52 % | -10.5 dB | 16,564 |

So on a real computer, set PCM to 0 dB (`amixer sset PCM 0dB`).

One more, which no mixer helps with: **a recorder can outlive the program
that started it.** `arecord | program` ends when it writes to a program that
is gone, so not before some sound comes. While it waits, it has the card,
and the next recording fails with "Device or resource busy". `pkill arecord`
in the test frees it.
