# Booting from a CD, a disk or a USB stick

`-kernel` and `-initrd` put a system straight into memory. That is quick,
and skips everything that a real machine does first: its BIOS finds a
medium, and a boot loader on it finds the kernel. `probes/boot-media/`
tests that part.

`make-iso.sh` makes one image for all three. A BIOS boots it from a CD, and
the same file copied onto a stick or a disk boots too:

    dd if=lab.iso of=/dev/sdX     # erases sdX: check the name twice

The script's first lines explain how one file can be both.

`media.sh` boots it in the three ways, with Tiny Core 17.1:

| As | Then Linux sees it as |
|---|---|
| CD | /dev/sr0 |
| disk | /dev/sda |
| USB stick | /dev/sdb, after the lab's own disk |

It also checks that the system can read its medium once it runs. That is a
second question: the BIOS reads the medium for the boot loader, and Linux
then needs its own driver. A system that keeps its extensions on the CD or
the stick depends on it.

What this doesn't show:

- **UEFI.** The image is for a BIOS. A computer without one needs another
  boot loader on it.
- **Old BIOSes.** SeaBIOS is recent and does everything right. A laptop of
  1997 may not boot from USB at all, or may read only the older kind of
  bootable CD.
- **Slow or worn media.** QEMU's CD never needs a second try.
