# In your own repository

A repository that makes something for Tiny Core can have the lab as a git
submodule, and a few lines in its Makefile:

    git submodule add https://gitlab.com/linichotmailca/qemu-lab.git qemu-lab

The lab wants to know one thing, the folder where your files are. It
doesn't care how they got there. After a build:

| You make | The folder has | Include |
|---|---|---|
| extensions | `foo.tcz`, with `foo.tcz.dep` and `foo.tcz.md5.txt` if there are any | `extensions.mk` |
| a system | `vmlinuz` and `core.gz` | `core.mk` |

Both files start with all their settings. A setting can be written before
the `include`, or given for one run: `make qemu-test QEMU_CPU=pentium2`.

Whoever clones your repository needs `git clone --recurse-submodules`, or
`git submodule update --init` afterwards. And add `cache/` to `.gitignore`:
the lab downloads Tiny Core and the dependencies to `cache/qemu/`.

## Extensions

    # Makefile
    QEMU_EXTENSIONS_DIR = build/out
    QEMU_EXTENSIONS     = foo foo-doc
    QEMU_NEEDS          = build/out/foo.tcz
    include qemu-lab/extensions.mk

`QEMU_NEEDS` is whatever target makes the extensions. The lab's targets make
it first.

| Target | What |
|---|---|
| `make qemu-test` | boot, load the extensions, run `test/run.sh` |
| `make qemu-test-alone` | one more boot for each of `TEST_ALONE`, with only what its `.dep` brings |
| `make qemu-test-peers` | several guests on one network, each running `PEERS_TEST_SCRIPT` |
| `make test` | these three, as far as they're set |
| `make qemu-video` | film the test, with its sound, to `build/qemu-video.mp4` |
| `make qemu-video-peers` | film several guests, side by side, with their sound if they have a card |
| `make qemu-boot BOOT=foo` | one more boot with other settings |
| `make qemu-shell` | a shell in Tiny Core, with the same disk |

docs/extensions.md says what happens in the guest and how to write
`test/run.sh`. The settings most used:

| Setting | What |
|---|---|
| `TEST_DEPS` | extensions that only the test needs: `Xvesa alsa` |
| `TEST_FILES` | more files for the test, each with a rule that makes it |
| `TEST_SCREEN = yes` | what the test prints is on the guest's screen too, for a film |
| `TEST_XKEYS = yes` | xkeys beside the script (docs/keys.md) |
| `QEMU_AUDIO = wav` | a sound card. What it played is in `$(QEMU_AUDIO_WAV)` |
| `QEMU_AUDIO = cables` | one that also records: a guest alone hears itself, two hear each other (docs/sound.md) |
| `QEMU_PEERS_AUDIO` | the same for several guests, when it's another one |
| `QEMU_BOOTCODES`, `QEMU_EXTRA` | more boot codes (`vga=788`), more options for QEMU |
| `QEMU_LOCAL_DIRS` | folders with extensions of yours that Tiny Core doesn't have |

If the build decides which extensions there are, let `QEMU_EXTENSIONS` look
in the folder. It's read when a target boots, after `QEMU_NEEDS` is made, so
the other targets work before there is any:

    QEMU_EXTENSIONS = $(basename $(notdir $(shell ls build/out/*.tcz 2>/dev/null)))

The results of each boot have the layout that docs/method.md describes:
`build/qemu-test/`, `build/qemu-alone/NAME/`, `build/qemu-peers/peer-N/`,
`build/qemu-boot/NAME/`.

### Did it play?

    audio-check: qemu-test
    	$(QEMU_HEARD) --min-seconds 5 $(QEMU_AUDIO_WAV)
    test: audio-check

### A boot with other settings

A program built for SSE2 needs another processor, a downloader needs a
network. `qemu-boot` boots what is built already, and builds nothing:

    dependents-test: qemu-test-alone
    	$(MAKE) qemu-boot BOOT=foo BOOT_DIR=build/qemu-n270 \
    	  QEMU_CPU=n270 TEST_DEPS=bar TEST_SCRIPT=test/dependents.sh
    test: dependents-test

Use `$(MAKE)`, not a variable for that target alone
(`dependents-test: QEMU_CPU = n270`): make gives such a variable to what
the target depends on too, so the main test would change processor.

### Film it

    make qemu-video TEST_SCRIPT=test/tour.sh QEMU_VIDEO_END="== the end"

The film is made when the test fails too: that's when one wants to see it.
docs/film.md explains the settings.

    film: qemu-video                  # the film in the README
    	cp $(QEMU_VIDEO) docs/foo.mp4

## A system

    # Makefile
    QEMU_SYSTEM = build/boot
    QEMU_NEEDS  = build/boot/core.gz
    include qemu-lab/core.mk

| Target | What |
|---|---|
| `make boot` | boot it, and start each program that Tiny Core 17.1's core.gz is made of |
| `make boot-nfs NFS_DIR=...` | boot it with its extensions on an NFS share (docs/network.md) |
| `make boot-shell` | a shell in it |

Three files of yours make `make boot` say more:

- **`test/checks.sh`**, your own checks, one a line:
  `check "sudo is 1.9" sh -c 'sudo -V | grep -q 1.9'`
- **`test/boot-log.txt`**, lines that the boot must print, for what only
  the kernel or Tiny Core's start-up says.
- `BOOT_FILES`, files that the checks use. They're in `$LAB`.

If your system leaves a program out, `SMOKE_SKIP` names its checks,
separated by commas, as the output names them.

To test extensions on that system instead of the official one, in the other
kind of repository: `QEMU_TINYCORE` is a folder with its vmlinuz and
core.gz, and `QEMU_TINYCORE_SOURCES` a list of its files to download
(`tinycore/download.sh`).

## Without a submodule

`tools/export.sh DIR` copies what boots (`boot/`, `keys/`, `machines/`,
`tinycore/`) into another repository, with the commit it came from and a
checksum of each file. It's for a repository that must build with no other
clone. The cost is that a fix here reaches it only with a new copy.
