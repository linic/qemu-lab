# Learning QEMU, by hand

The lab's scripts end in one QEMU command each. This page types such
commands by hand, from the smallest up, so that nothing in `boot/qemu.sh`
stays a mystery. Run them from the lab's top folder, after:

    tinycore/download.sh        # Tiny Core 17.1, into cache/tinycore/

## 1. Emulating or virtualizing

QEMU can run a guest in two ways:

- **Virtualization (KVM):** the guest's instructions run directly on your
  processor. Fast. But your processor has SSE, so an SSE instruction works
  in the guest whatever `-cpu` says.
- **Emulation (TCG, the "Tiny Code Generator"):** QEMU translates each
  instruction. Slower, but QEMU decides what each one does, so it can refuse
  those that the emulated processor lacks.

To learn whether a program would crash on an old processor, you need the
second: `-accel tcg`.

## 2. One program

`qemu-i386` emulates a 32-bit processor for one Linux program. When the
program asks the system for something, to open a file or to print, QEMU
passes the request to your own kernel.

    probes/cpu/build.sh out/cpu
    qemu-i386 -cpu pentium2 out/cpu/cpu-says
    qemu-i386 -cpu pentium2 out/cpu/sse; echo "exit status $?"
    qemu-i386 -cpu pentium3 out/cpu/sse; echo "exit status $?"

The first `sse` dies with "Illegal instruction" and status 132: 128 plus 4,
the number of the signal SIGILL. `qemu-i386 -cpu help` lists the processors.

Most programs also need a loader and libraries, which Tiny Core's core.gz
has:

    mkdir -p out/root
    (cd out/root && zcat ../../cache/tinycore/core.gz | cpio -idm --no-absolute-filenames)
    qemu-i386 -cpu pentium2 -L out/root -E LD_LIBRARY_PATH=/lib:/usr/lib out/root/bin/busybox uname -m

- cpio complains about device files when you aren't root. That's fine here.
- `-L out/root`: when the program opens /lib/something, QEMU looks in
  out/root/lib first.
- `-E LD_LIBRARY_PATH=...`: without it, the loader may find your own
  system's 32-bit libraries, and stop with "version not found".

This way has no RAM limit, no boot and no kernel of the guest's. The
program uses your files and your network. It answers one question quickly:
does this program use an instruction that the processor lacks?

## 3. A whole PC

`qemu-system-i386` emulates a processor, RAM, an IDE controller, a VGA card,
a serial port and a BIOS:

    qemu-system-i386 -accel tcg -cpu pentium3 -m 128 \
      -kernel cache/tinycore/vmlinuz -initrd cache/tinycore/core.gz

- `-m 128`: megabytes of RAM.
- `-kernel`, `-initrd`: QEMU puts them in memory itself, as a boot loader
  would. No disk is needed.
- `-append "WORDS"` would add the kernel's command line.

It opens a window. Without a desktop, `-display curses` draws the text
screen in your terminal, over ssh too. Press Esc then 2 for the monitor
(section 4), and type `quit` there.

A kernel with a serial driver can use your terminal as its console:

    qemu-system-i386 -accel tcg -cpu pentium3 -m 128 \
      -kernel cache/tinycore/vmlinuz -initrd cache/tinycore/core.gz \
      -append "console=ttyS0" -nographic

You see the boot, and no prompt: Tiny Core only starts a shell on the
screen. Ctrl-a then x quits. (`boot/qemu.sh -i` gives a shell there, by
adding one line to the guest's /etc/inittab.)

## 4. The monitor

QEMU has a command line of its own, apart from the guest's. Put it on a
socket, and any terminal can use it (`socat` is in a package of that name):

    qemu-system-i386 -accel tcg -cpu pentium3 -m 128 \
      -kernel cache/tinycore/vmlinuz -initrd cache/tinycore/core.gz \
      -display none -monitor unix:out/monitor,server,nowait &
    sleep 20
    (echo "screendump out/screen.png -f png"; sleep 1) | socat - unix-connect:out/monitor
    (echo "info registers"; sleep 1) | socat - unix-connect:out/monitor
    (echo "quit"; sleep 1) | socat - unix-connect:out/monitor

`screendump` shows the screen of a guest that has no window, and that
finds many problems. A 560Z kernel once stopped after "Starting udev
daemon": the picture showed where, and the cause was a missing /dev/zram0,
which the word `nozswap` avoids.

`help` lists the rest. `system_powerdown` presses the power button, and
`sendkey ctrl-alt-f2` types.

## 5. Your files in the guest

**In the initramfs**, for small files. A second archive after the first
adds files to it, or replaces them:

    mkdir -p out/more/opt
    printf '#!/bin/sh\necho "hello from bootlocal" > /dev/console\n' > out/more/opt/bootlocal.sh
    chmod +x out/more/opt/bootlocal.sh
    (cd out/more && find opt | cpio -o -H newc -R 0:0 | gzip) > out/more.gz
    cat cache/tinycore/core.gz out/more.gz > out/initrd.gz

Boot section 3's last command with `-initrd out/initrd.gz`, and the line
appears at the end. `-H newc` is the format that Linux reads, and `-R 0:0`
makes the files root's.

**On a disk**, for big ones, which would take the guest's RAM otherwise:

    mkdir -p out/files && echo "from the host" > out/files/note.txt
    mke2fs -q -t ext2 -d out/files out/disk.img 16M

Add `-drive file=out/disk.img,format=raw,if=ide` to the command. In the
guest: `sudo mkdir -p /mnt/sda; sudo mount /dev/sda /mnt/sda`. `mke2fs -d`
fills the disk without root and without mounting anything.

Read a file back once QEMU has stopped, not before, since the guest may
still hold what it wrote:

    debugfs -R "cat /note.txt" out/disk.img

## 6. All of it together

Now `boot/qemu.sh` has no secrets left. It makes the archive and the disk,
boots, waits, and reads the answer. See its command line for yourself:

    boot/qemu.sh -m pentium3-128mb cache/tinycore/vmlinuz cache/tinycore/core.gz \
      tests/probes/who & sleep 2; ps -C qemu-system-i386 -o args; wait

Two of its habits save a lot of waiting. `-no-reboot` ends QEMU when a
kernel panics, where it would otherwise boot again forever. And a time limit
ends a guest that hangs.

## Then

- docs/method.md: how the lab gets its probes in and their answers out.
- docs/extensions.md: an extension, loaded and tested.
- docs/cpu-models.md: what emulated processors really refuse.
- `qemu-system-i386 -device help` lists every card that yours can emulate.
