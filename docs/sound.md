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

## Two guests, wired together

`probes/sound/pair.sh` gives each guest an AC97, and joins one's output to
the other's input through a PulseAudio started for the test. One plays, the
other records, and the recording is measured. That is how to test a program
that talks through sound cards.

Four things that cost time to find:

- **QEMU's `wav` output has no input.** A guest that records from it waits
  forever.
- **Tiny Core starts with the card muted.**
- **Capture has to be at 100%.** QEMU takes the capture level for a volume,
  and what the driver calls 0 dB records silence.
- **The recording source is ignored.** Mic and Line give the same sound.
