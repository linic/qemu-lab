# Memory: how little is enough

## The smallest RAM that boots

`probes/memory/min-ram.sh` halves its way to the smallest RAM that a
system boots in and still runs a program:

| System | Boots in | Not in | What stops it |
|---|---|---|---|
| Tiny Core 17.1, official | 71 MB | 70 MB | "incomplete write": no room to unpack core.gz |
| tcl-core-560z 6.18.24.17.1 | 40 MB | 39 MB | it starts, and crawls for lack of memory |
| one made for 32 MB, kernel 4.19 | 20 MB | 19 MB | the initramfs isn't unpacked, so there is no root |

The hard moment is early. Linux unpacks the initramfs while the compressed
file is still in RAM, so for a while it needs the kernel, the compressed
files and the unpacked ones. That is why a system can have plenty left once
it has booted, and still not boot in a little less.

Two things to know before trusting such a number:

- **A guest short of memory often crawls instead of stopping.** The probe
  gives each size 200 seconds. The 560Z's system passes in 40 MB with that,
  and fails with 90. On a busy computer even 200 may be too few: run the
  probe alone, or set `TIMEOUT`.
- **QEMU's RAM isn't a laptop's.** A real BIOS keeps some for itself, and
  the drivers for real cards take theirs.

## What to measure inside

- **MemAvailable** in /proc/meminfo, before and after each step. It counts
  what the kernel could hand out without swapping, cache included, and that
  decides whether the next program starts.
- **VmRSS** in /proc/PID/status for one program.
- **`df -i /`** for the inodes of a root that lives in RAM.

## Out of inodes before out of RAM

### What happens

`tce-load -i vim.tcz` fails with

    touch: /usr/local/tce.installed/gvim-base: No space left on device

while `df -k /` shows 18 MB free.

### Why

Tiny Core's /init remounts the root (the initramfs) with

    mount / -o remount,size=90%,nr_inodes=$inodes

where `$inodes` is MemFree in kB divided by three: about 5,700 at
32 MB. The core uses about 940. tce-load mounts an extension's
squashfs and links each of its files into the root, one link and so
one inode for each file, plus one for each folder it makes.

`probes/memory/tcz-files.sh` lists the extensions by file count, which is what
they will cost. With ncursesw packed as one extension holding all
2,900 terminal descriptions, ncursesw alone took 3,000 inodes, and
vim's runtime (gvim-base, 2,000 files) then had no room.
`probes/memory/inodes.sh` shows it: `df -i /` before and after each tce-load.

### What fixes it

Fewer files, not more inodes. Raising nr_inodes would let the links
in, but each costs RAM: about 0.7 kB (an inode and a directory entry),
so gvim-base's 2,000 links take 1.4 MB of MemAvailable. Tiny Core
splits ncursesw in four (ncursesw with 17 descriptions,
ncursesw-terminfo with the rest, ncursesw-utils, ncursesw-dev);
packed that way, ncursesw has 32 files and tmux and vim both load in
32 MB.

## Making a locale in 32 MB

### What happens

tmux 3 refuses to start without a UTF-8 locale. Tiny Core's way to
make one is glibc_apps' localedef with glibc_i18n_locale's sources:

    sudo localedef -i en_US -f UTF-8 en_US.UTF-8

In QEMU at 32 MB this ran for 13 minutes without finishing.

### Why

localedef builds the whole UTF-8 character map in memory before it
writes anything. `probes/memory/localedef-memory.py` measures it, in a chroot and
without QEMU (the largest
resident size of the finished localedef, from getrusage): about
52 MB for C.UTF-8 and 92 MB for en_US.UTF-8. With no swap, a 32 MB
machine can't hold that; the kernel drops and rereads program pages
instead of failing, so it doesn't stop, it crawls.

### The way around it

Compile the locale where there is memory, once, and carry the result.
`localedef --no-archive -i C -f UTF-8 DIR/usr/lib/locale/C.utf8`
writes a folder of files (412 KB for C.UTF-8) where by default it would
add to /usr/lib/locale/locale-archive. glibc looks for "C.UTF-8" in
/usr/lib/locale/C.utf8: it writes the codeset in lower case without
the dash. The files are for the glibc that made them, so they are built
with the product's own glibc. C.UTF-8 sorts by code point, so it has
no big collation tables; tmux tries it by itself when LANG and LC_ALL
name no UTF-8 locale.
