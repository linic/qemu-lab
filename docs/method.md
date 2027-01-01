# How the lab works

## One boot, one probe

A probe answers one question: a script to run in the guest, with the files
it needs. `boot/qemu.sh` boots a Tiny Core, runs the probe in it, prints what
it said and exits with its status. So a probe works like any command, in a
terminal, in a Makefile or in a loop.

    boot/qemu.sh -m pentium-32mb vmlinuz core.gz my-probe

`my-probe/` is a folder with a `run.sh`. The smallest one is
`tests/probes/who/`.

## Getting the probe in

The system under test isn't changed. Its core.gz is an initramfs, a
compressed cpio archive, and Linux unpacks as many of them as it finds, one
after the other, a later file replacing an earlier one. `boot/initrd.sh`
makes a second, small archive and puts it after core.gz. (Whoever has
remastered Tiny Core knows this.)

When the probe starts is the choice behind `-s`:

- **`tc`**, without `-s`: Tiny Core starts as it always does, then runs the
  probe from `/opt/bootlocal.sh`, as the user tc. That is where `tce-load`
  works, and `sudo` too.
- **`root`:** the same, as root.
- **`first`:** the kernel starts the lab's script as the first process
  (`rdinit=/lab/first.sh`), and Tiny Core's own start-up never runs. It
  takes seconds. The probe sees the kernel, the drivers and the programs,
  but no services and no logged-in user.

## Getting the answer out

- **`-o disk`:** the probe's folder becomes an ext2 disk, `/mnt/sda` in the
  guest. The output goes on it, and so does what a probe leaves in
  `$LAB_ARTIFACTS`. The host needs neither root nor a mount: `mke2fs -d`
  fills the disk and `debugfs` reads it. Big files stay on the disk, out of
  RAM.
- **`-o raw`:** the text goes straight onto a blank disk, with no file
  system. For a kernel without ext2. The probe then travels in the
  initramfs, so it takes RAM.

Neither needs a serial port. Some kernels have no driver for one:
tcl-core-560z's doesn't.

The guest finds the lab's disk by a mark in its first bytes, not by its
name. Names change (a CD or a USB stick comes first, virtio says vda), and
Tiny Core's core.gz has a /dev/sda file even when there's no such disk.
The mark also means that the guest writes on no other disk.

With `-d DIR` you keep the results. The folder is always laid out like this:

| File | What |
|---|---|
| `output.txt` | what the probe printed |
| `serial.log` | the serial console: the kernel's messages, and what the probe prints. `tail -f` follows it |
| `artifacts/` | the files that the probe left in `$LAB_ARTIFACTS` |
| `screen.png` | the screen, if the time ran out |
| `audio.wav` | what the guest played, with a sound card (`-p` or `-c`) |
| `film/` | the pictures, if it was filmed |

## What a probe finds in the guest

| Name | What |
|---|---|
| `$LAB` | the probe's folder |
| `$LAB_ARTIFACTS` | the folder for files to bring back |
| `$LAB_PEER`, `$LAB_PEERS` | on a network of several guests: its number, and how many there are |

## Something beside the guest

`-w COMMAND` runs a command on the host while the guest runs. It finds
QEMU's side in the folder `$LAB_RUN`: `monitor.in`, where it can write any
command for QEMU's monitor, and `serial.log`, which grows as the guest
speaks. That is enough to type, move the mouse and take pictures, in a guest
that knows nothing about it. `film/hands.sh` has functions for it, and
docs/film.md an example.

The guest can ask, too. Its second serial port leads to
`boot/requests.sh` on the host, which types, takes a picture, or holds
several guests until all have arrived. docs/keys.md and docs/network.md have
the functions for a test.

## When nothing comes back

| Status | Meaning | Look at |
|---|---|---|
| 124 | the time ran out | the picture of the screen (`-d DIR`, then `DIR/screen.png`) |
| 125 | QEMU itself failed, or a `-w` command, or an option is wrong | its message |
| 126 | the guest stopped without an answer | the end of `serial.log`: often a kernel panic |

The lab keeps these apart because they send you to different places. The
picture matters most for a kernel without a serial port, whose log stays
empty, and for a boot that stops in Tiny Core's own start-up: what that
prints is on the screen, as on a real computer. `-a CONSOLE=/dev/ttyS0` puts
it in `serial.log` instead.

## Finding a cause

Each failure in docs/wifi.md was found the same way:

1. Run the probe.
2. Read the first line in the logs that says something failed.
3. Guess what it means, and change one thing.
4. Run the probe again.

So a good probe prints the lines that told the story last time. The next
run then shows at once which of the known failures it hit.

## Traps for whoever writes a probe

- **Small systems lack common commands.** One may have no `dd`, `od` or
  `ip`.
- **A device's file isn't the device.** A sound card's or a disk's file can
  be there before the driver answers. Ask the device something, and retry.
- **A network card needs a few seconds** to find its emulated cable. Before
  that: "No route to host". The lab waits for it before the probe starts, but
  a card that the probe itself brings up needs the same.
- **What was typed takes a moment to run.** The key has arrived, but the
  shell hasn't finished. Wait for the file that the command writes.
- **No folder named `tce` on a disk.** Tiny Core's start-up takes it for its
  own and loads extensions from it.
- **A guest has little entropy.** A program that waits for random numbers,
  like hostapd, may refuse at first where a real machine wouldn't
  (docs/wifi.md, the fifth failure).
