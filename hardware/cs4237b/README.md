# An emulated CS4237B

The ThinkPad 560Z's sound chip, for QEMU 8.2.2.

- `build-qemu.sh`: builds that QEMU in `cache/`, beside the installed one.
- `qemu-8.2.2-cs4237b.patch`: what it adds to QEMU's cs4231a card. It has
  the licence of the file it changes, MIT.
- `csc0000.asl`: the ACPI table that announces the chip to Linux.

`probes/sound/card.sh cs4237b` uses them. docs/sound.md says what they can
and can't show.
