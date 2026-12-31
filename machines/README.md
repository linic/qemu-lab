# Machines

A machine is a file of settings that `boot/qemu.sh -m` reads: the
processor, the RAM, the kind of disk, the network card, words for the
kernel, and how long to wait.

Each line looks like `: "${RAM:=32}"`. `:` is a command that does nothing,
and `${RAM:=32}` gives `RAM` the value 32 unless it has one already. So
one run can change one setting:

    RAM=48 boot/qemu.sh -m pentium-32mb ...

| Machine | Processor | RAM | For |
|---|---|---|---|
| `486` | 486 | 128 MB | extensions compiled for an i486 |
| `pentium-32mb` | Pentium | 32 MB | a small system on a laptop of 1997, like the Toshiba 440CDX |
| `560z` | Pentium II | 64 MB | tcl-core-560z, the ThinkPad 560Z |
| `pentium3-128mb` | Pentium III | 128 MB | the official Tiny Core 17 |

A machine is for one computer or one system, not for each processor. The
`560z` has a word for its own kernel (`nozswap`), which turns off another
system's swap in memory. So for a Pentium II with nothing else to it, use
`CPU=pentium2 RAM=1024 boot/qemu.sh -m 486 ...`, or in a repository
`QEMU_CPU = pentium2`, with the machine left as it is.

`TIMEOUT` is in seconds of the host's clock, and emulation is slow. A busy
or older computer may need several times more than the one the limit was
tried on: `TIMEOUT=1200 boot/qemu.sh ...`.
