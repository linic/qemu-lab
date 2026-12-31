# Testing an extension

Someone made foo.tcz. Does it load on a plain Tiny Core, find its
libraries, and run on an old processor?

    tinycore/download.sh
    extensions/probe.sh -t my-test/run.sh out/probe path/to/foo.tcz
    boot/qemu.sh -m 486 -d out/foo cache/tinycore/vmlinuz cache/tinycore/core.gz out/probe

The first command downloads Tiny Core 17.1, once. The second makes a probe:
a folder with foo.tcz, everything that its `.dep` leads to, and your test.
The third boots it. Without `-t`, loading it and checking its libraries is
the whole test.

A repository that makes extensions gets the same as `make qemu-test`:
docs/in-a-repository.md.

## What happens in the guest

1. **The machine.** It prints Tiny Core's release, the processor and what it
   has (`-sse` means that it hasn't), and the memory.
2. **The load.** `tce-load -i` loads each extension, as the user tc, the way
   a person loads one they downloaded. tce-load finds the dependencies
   through the `.dep` files and runs the start-up scripts.
3. **The libraries.** Every program of every loaded extension goes through
   `ldd`. A missing library fails the test if the program is in an extension
   under test, and is a warning in one of its dependencies. Static
   programs, such as Go's, need no library and are only counted. This finds a
   `.dep` that forgets something. Try it on Tiny Core's own bc.tcz: at the
   time of writing, its `.dep` doesn't bring readline.
4. **Your test**, a script for BusyBox's sh. Its exit status is the result.

The guest has no network, so nothing is downloaded there. What was on the
disk is what was tested.

## Where the dependencies come from

`tinycore/extensions.sh` finds them, for `probe.sh` and for you:

    tinycore/extensions.sh out/x Xvesa aterm

It looks beside the extension, then in the folders you name with `-l`, then
on Tiny Core's mirrors. Downloads stay in `cache/tcz/`, checked against
their `.md5.txt` and against Tiny Core's own list, because a mirror can be
weeks behind.

A `.dep` can name `alsa-modules-KERNEL.tcz`, where KERNEL is the running
kernel's release. `-k vmlinuz` tells the script which kernel that will be.

## Writing the test

Everything in the script's folder goes to the guest with it, and the script
starts in that folder. It sees:

| Variable | What |
|---|---|
| `TCZ_ARTIFACTS` | where to leave files: they end up in `artifacts/` of the results |
| `TCZ_EXTENSIONS`, `TCZ_TEST_DEPS` | the extensions under test, and those that only the test needs |
| `TCZ_NAME`, `TCZ_VERSION` | the first extension, and its version if you gave it (`-v TCZ_VERSION=1.2`) |
| `TCZ_ALONE` | the extension that is tested without the others made with it |
| `TCZ_PEER`, `TCZ_PEERS` | on several guests: this one's number, and how many |

`-v "A=B"` adds a variable of your own, which the test sees like the others.
Its name is in capitals and `_`. In a repository, it's
`QEMU_VARIABLES = A=B`.

    #!/bin/sh
    # test/run.sh, for a command foo
    foo --version | grep -q "$TCZ_VERSION" || { echo "wrong version"; exit 1; }
    foo --self-test > "$TCZ_ARTIFACTS/self-test.log" || exit 1

- **What only the test needs** (an X server, a client for a server) goes in
  `-n`, not in the `.dep`. It's loaded last, so a `.dep` that forgets it
  still fails.
- **The disk is root's.** Write in `/tmp`, `$HOME` or `$TCZ_ARTIFACTS`.
- **A line `== something`** starts a section. In a film, it's a chapter.
- **Programs left running** are stopped when the test ends.

### With a window

    . /mnt/sda/tcz-x.sh
    tcz_start_xvesa 800x600x16 || exit 1
    foo &
    tcz_wait_for_picture foo-started 60 || exit 1

`tcz-x.sh` starts Xvesa (`-n Xvesa` brings it) and takes pictures from
inside, with `imlib2_grab`:

| Function | What |
|---|---|
| `tcz_start_xvesa [SIZE]`, `tcz_stop_xvesa` | the X server |
| `tcz_screenshot NAME` | a picture, `NAME.png` among the artifacts |
| `tcz_wait_for_picture NAME SECONDS` | wait until the screen isn't empty any more |
| `tcz_wait_until_still NAME SECONDS` | wait until it has stopped changing |
| `tcz_screenshots_differ A B` | did something change? |

To type and click in that window: xkeys, in docs/keys.md.

### On the console

With `-a vga=788` for `boot/qemu.sh`, the console is an 800x600
framebuffer, `/dev/fb0`. `tcz-keys.sh` types at Tiny Core's prompt and takes
pictures: docs/keys.md.

### A demonstration that loads the extension itself

With `-L`, nothing is loaded and no library is checked. The script loads
`/mnt/sda/extensions/foo.tcz` itself, for instance by typing the command at
the prompt, so that a film shows it.

## With sound

`-p` gives the guest an AC97, whose driver comes with `alsa` (`-n alsa`).
What it plays goes to `audio.wav` in the results:

    boot/qemu.sh -m 486 -p -d out/foo ...
    film/heard.sh --min-seconds 1 out/foo/audio.wav

`heard.sh` says how long the sound is, how much of it isn't silent, and
fails on silence. docs/film.md puts it in a film.

A test that records needs `-c` instead of `-p`. In the test:

    . /mnt/sda/tcz-sound.sh
    tcz_sound_ready || exit 1             # waits for the card, turns it up
    aplay -q -D "$TCZ_SOUND" note.wav

docs/sound.md says why, and how to wire two guests to each other.

Two things about Tiny Core's ALSA:

- `alsa.tcz` alone can't open ALSA's `default` device. Play on
  `plughw:0,0`, which is `$TCZ_SOUND`, or load `alsa-config` too.
- `alsaloop` needs `libsamplerate.tcz`, which `alsa.tcz`'s `.dep` doesn't
  bring.

## What a pass proves

- The real `tce-load`, with its loop mounts, links and start-up scripts, on
  the real kernel and core.gz.
- The `.dep` files: the library check and the load depend on them.
- That the code which ran has no SSE and no cmov (on `-m 486`).

And what it doesn't:

- **Code that didn't run**, and the instructions that QEMU runs anyway: the
  long NOP, MMX and `rdtsc` on a 486. Scan the program too:
  docs/cpu-models.md.
- **A `.dep` with a line too many** still passes.
- **`copy2fs.flg`** and `tce-load -ic`: the test loads with loop mounts.
- **64 MB or less.** The official Tiny Core needs about 80 MB to unpack
  itself.
- What no emulator shows: docs/limits.md.

## A network, for one run

`-n user` for `boot/qemu.sh` lets the guest out through this computer.
Whatever this computer's network does, the guest gets too. Behind a proxy
that opens HTTPS connections, a program in the guest sees the proxy's
certificate and refuses it. The test then has to add that proxy's authority
to `/usr/local/etc/ssl/certs/ca-certificates.crt`, in a new file, because
that one is a link into `ca-certificates.tcz`, which is read-only.

A test that everyone runs is better without the internet:
docs/network.md has a closed world with servers of your own.
