# qemu-lab

Try things on Tiny Core without a spare computer: boot it in QEMU, ask it
one question, get the answer back on the command line. Does this extension
load and run on a 486? Does my core.gz fit in 32 MB? Will the sound driver
play? Does this image boot from a USB stick?

It's for Tiny Core Linux 17.x on 32-bit PCs, and for systems made from it.
Most of it is short shell scripts that end in one QEMU command each, written
to be read.

## Try it

On Debian or Ubuntu:

    sudo apt-get install qemu-system-x86 e2fsprogs cpio curl squashfs-tools
    tinycore/download.sh
    boot/qemu.sh -m pentium3-128mb cache/tinycore/vmlinuz cache/tinycore/core.gz tests/probes/who

Half a minute later:

    system: TinyCoreLinux 17.1
    kernel: Linux 6.18.35-tinycore i686
    user: tc
    model name	: Pentium III (Katmai)
    MemAvailable:      70364 kB
    exit status: 0

`tests/probes/who/run.sh` asked the questions. Copy that folder, change its
`run.sh`, and you have a probe of your own.

An extension takes two commands. This loads bash from Tiny Core's mirrors on
an emulated 486, and checks that no library is missing:

    tinycore/extensions.sh out/bash bash
    extensions/probe.sh out/probe out/bash/bash.tcz
    boot/qemu.sh -m 486 cache/tinycore/vmlinuz cache/tinycore/core.gz out/probe

And this is a shell in Tiny Core, in your terminal:

    boot/qemu.sh -m 486 -n dhcp -i cache/tinycore/vmlinuz cache/tinycore/core.gz

## What do you want to do?

| | Read |
|---|---|
| learn QEMU, from one command up | [learn-qemu.md](docs/learn-qemu.md), then [method.md](docs/method.md) |
| test an extension | [extensions.md](docs/extensions.md) |
| have `make qemu-test` in a repository that makes extensions, or `make boot` in one that makes a core.gz | [in-a-repository.md](docs/in-a-repository.md) |
| type, click and take pictures in a test | [keys.md](docs/keys.md) |
| film a program, with its sound | [film.md](docs/film.md) |
| test a program that records, or two that talk through their sound cards | [sound.md](docs/sound.md) |
| test several computers on one network, a download, an NFS share | [network.md](docs/network.md) |

## What's here

| Folder | What |
|---|---|
| `boot/` | `qemu.sh` boots one guest and runs a probe in it; `peers.sh` boots several on one network; `cables.sh` joins their sound cards |
| `machines/` | the emulated computers: processor, RAM, cards |
| `tinycore/` | Tiny Core's files: the system, and extensions with all they depend on |
| `extensions/` | a test for extensions: load them, check their libraries, run a script |
| `keys/` | names of keys, and xkeys, which types and clicks in a window of X |
| `film/` | a film of one guest or several, with their sound; typing and moving the mouse from outside |
| `probes/` | the questions, ready to ask |
| `hardware/` | hardware that QEMU lacks: the ThinkPad 560Z's sound chip |
| `extensions.mk`, `core.mk` | make targets for other repositories |
| `tests/` | the lab's own tests |
| `tools/` | downloading with a checksum, copying the lab, publishing it |

Each script starts with what it does, how to call it and what it needs.

## The probes

| Question | Command |
|---|---|
| Does every program of this core.gz work? | `probes/core/core.sh` |
| Which instructions does an emulated processor refuse? | `probes/cpu/cpu.sh` |
| What is the smallest RAM that this boots in? | `probes/memory/min-ram.sh` |
| How much room do extensions take in a small root? | `probes/memory/inodes.sh` |
| Does the sound driver play, at the right pitch? | `probes/sound/card.sh` |
| Can two computers talk through their sound cards? | `probes/sound/pair.sh` |
| Does a download work, from a server I control? | `probes/network/fake-server.sh` |
| Do several guests hear each other? | `probes/network/guests.sh` |
| Can the extensions be on an NFS server? | `probes/nfs/nfs.sh` |
| Does WPA2 work, with no Wi-Fi card? | `probes/wifi/wifi-hwsim.sh` |
| Does this boot from a CD, a disk, a USB stick? | `probes/boot-media/media.sh` |

Two more don't use QEMU: `probes/memory/tcz-files.sh` counts the files of
extensions, and `probes/memory/localedef-memory.py` measures a program in a
chroot. They belong to the stories in docs/memory.md.

## The rest of the guide

- [cpu-models.md](docs/cpu-models.md): what emulated processors really
  refuse.
- [memory.md](docs/memory.md), [sound.md](docs/sound.md),
  [wifi.md](docs/wifi.md), [boot-media.md](docs/boot-media.md): what each
  kind of probe found.
- [limits.md](docs/limits.md): what a pass in QEMU doesn't tell you.
- [decisions.md](docs/decisions.md): why the lab works as it does, and what
  is easy to break in it.
- [elsewhere.md](docs/elsewhere.md): other projects worth reading.

## Testing the lab

    make check      # reads the scripts and tries what needs no guest
    make test       # boots guests: about ten minutes
    make test-xkeys test-film test-sound test-nfs test-560z
                    # need more: see the Makefile

`make check` and `make test` need more than booting a guest does:

    sudo apt-get install shellcheck python3 ffmpeg qemu-user gcc xorriso isolinux syslinux-common file

## Licence

GPL-2.0-or-later, except two files: `hardware/cs4237b/qemu-8.2.2-cs4237b.patch`
has the licence of the QEMU file it changes, MIT, and
`boot/guest/inittab-serial` is Tiny Core's `/etc/inittab` with one line added,
GPL-2.0-only.
