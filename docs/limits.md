# What a pass in QEMU doesn't tell you

QEMU answers "does it boot, does it run, does it fit" in seconds, as often
as you like. A real machine still has the last word on these:

- **Instructions.** QEMU runs some that the real processor refuses:
  docs/cpu-models.md. Scan the programs too.
- **Speed.** An emulated Pentium on a fast computer is faster than a real
  one, and a slow computer makes it slower. `-x "-icount shift=2"` ties the
  guest's clock to the number of instructions, one every 4 ns. That makes
  runs comparable with each other. It is no model of a real processor, where
  a memory access costs far more than an addition.
- **Drivers.** QEMU has a few well-known cards. A driver for anything else
  isn't tested, and a real card has faults that an emulated one doesn't.
- **Firmware.** SeaBIOS has ACPI and APM 1.2, and no Plug and Play BIOS.
  Laptops of the 1990s differ in all three.
- **Memory.** A real machine keeps some for itself: docs/memory.md.
- **Keys held down.** QEMU's keyboard sends no repeats on its own.
- **Sound and pictures.** The lab measures a pitch. It doesn't hear a
  crackle. A film (docs/film.md) lets a person listen, to what an emulated
  card was given.

And two that are about the test:

- **A time limit measures the host.** One package's test needed 6.5 minutes
  on one computer and up to 45 on another. A test that fails while another
  build runs beside it has often only run out of time.
- **A probe sees what it asks.** When a real machine shows something new, add
  the question to the probe.
