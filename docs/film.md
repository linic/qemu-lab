# A film of a guest, with its sound

A test says whether a program ran. A film shows it, and lets you hear it.

    film/film.sh film.mp4 -m pentium3-128mb KERNEL INITRD PROBE

It takes the arguments of `boot/qemu.sh`, adds a sound card, and films the
screen from QEMU's first picture until the guest powers off. Settings go in
the environment. The ones that choose what is shown:

| `film/film.sh` | `make qemu-video` | What |
|---|---|---|
| `FROM`, `TO` | `QEMU_VIDEO_START`, `QEMU_VIDEO_END` | where the film starts and stops: seconds, or a part of a line `== ...` that the test prints |
| `CROP` | `QEMU_VIDEO_CROP` | a part of the screen: `448x480` is the middle, `448x480+0+0` a corner |
| `FPS` | `QEMU_VIDEO_FPS` | pictures a second: 8, in the recording and in the film |
| `CODEC` | `QEMU_VIDEO_CODEC` | how the film is compressed: `h264`, or `mpeg4` for an old computer |
| `SOUNDS` | `QEMU_VIDEO_SOUNDS` | how many sounds there should be, from one guest |

The lines `== ...` are also the film's chapters, which a player lists (VLC:
Playback, Chapter). A film that starts with the boot has a first one named
"boot". One that starts in the middle of a chapter has that chapter first.

What a test prints goes to the serial console, which isn't on the screen. The
film of a test that only prints would show the boot, then Tiny Core's prompt.
`film/film.sh film.mp4 -t ...`, or `TEST_SCREEN = yes` in a repository, shows
it on the screen too:

- The screen is emptied first, and the lines come about once a second. Tiny
  Core's prompt can land among the first ones, and the kernel writes there too.
- A test that types on the console, draws on it or opens a window shows
  itself, and needs none of this.
- The guest powers off when the test ends. `sleep 5` as the last command
  leaves time to read the last lines.

The recording has everything, whatever the film shows. If you keep it
(`KEEP=DIR`; make keeps it in `build/qemu-test/`), another film from it
takes seconds and no boot:

    film/join.py --from "== test/" --to "== the end" --crop 448x480 DIR film.mp4

`film/example.sh` is a small one to start from: three notes with silences
between them, and a screen that turns white while each one plays.

    tinycore/download.sh
    film/example.sh notes.mp4 cache/tinycore/vmlinuz cache/tinycore/core.gz

Another sound card goes in `CARD`. The ThinkPad 560Z's chip (docs/sound.md):

    iasl -p csc0000 hardware/cs4237b/csc0000.asl
    export MACHINE=560z QEMU=cache/qemu-cs4237b/qemu-cs4237b
    export CARD="-acpitable file=csc0000.aml -device cs4231a,iobase=0x534,irq=5,dma=1,audiodev=lab"

## Pictures a second

QEMU is asked for 8 pictures a second, and the film has 8. A film with 25
would show nothing more: ffmpeg would fill it with copies, each picture three
or four times. Copies take little room in the file, but a player still has to
work on every one.

More pictures make typing smoother, and take the computer's time while the
guest runs: about 1 % of a processor core for each picture a second, at
720x400 on a 2.1 GHz Xeon. 8 are enough to read what a test does. Ask for 12
or more when movement matters, and look at "Did the guest keep up?" below.

## A film for an old computer

H.264 is the default: a modern player shows it without effort, it makes the
smallest file, and every browser plays it. Most browsers don't play MPEG-4.
On an old processor, `CODEC=mpeg4` (`--codec mpeg4` for join.py) is
lighter to show. A film of 6 minutes and 26 seconds, 720x480, whose pictures
ffmpeg decoded on a 2.1 GHz Xeon with nothing newer than MMX:

| Film | Processor time | Size, with 3 MB of sound |
|---|---|---|
| H.264, 25 pictures a second | 5.3 s | 6.2 MB |
| H.264, 12 | 2.7 s | 6.1 MB |
| H.264, 8 | 1.9 s | 5.9 MB |
| MPEG-4, 12 | 0.9 s | 13.4 MB |
| MPEG-4, 8 | 0.7 s | 12.1 MB |

The proportions are what counts: an old processor needs far more time for
each, and its player also has to draw the picture and play the sound. `CROP`
helps again, since the work follows the number of points.

The recording stays, so one test can give both films:

    film/join.py --codec mpeg4 build/qemu-test light.mp4

## The sound's place

QEMU gives two things that don't fit together: pictures, one whenever you
ask, and a WAV file that holds only the moments when the card played. Three
notes with 2 seconds between them come out as one sound without a gap.

`film/record.py` notes the length of that file each time it grows. A sound
of 44,100 samples a second, with two sides of 2 bytes, takes 176,400 bytes
a second. So a line "at 12.345 s, 81,964 bytes" says that these bytes
(without the 44 of the header) last 0.464 s, and that the sound began at
11.881 s. `film/join.py` does that for every line:

| The beginning, from one line to the next | What happened |
|---|---|
| stays the same | the sound goes on |
| jumps | a silence, as long as the jump |
| creeps up | the guest is a little too slow for its own sound |

A look at the file can come late, never early. So each beginning is
corrected to the smallest one after it, and even 12 looks a second are
enough.

Then join.py writes a WAV as long as the film, puts each sound at its
moment, and gives both to ffmpeg.

In the film of `film/example.sh`, the screen turns white 0.1 to 0.2 s after
the note starts. One picture lasts 0.13 s, and the guest needs a
moment to draw. It's the same with the 560Z's chip. In the sound itself, the
time between two notes is the guest's own to 0.01 s.

A sound's last 4,096 bytes at most (0.02 s) can land at the start of the
next one: QEMU writes in blocks of that size.

## Did the guest keep up?

An emulated 486 may be too slow to play and draw at once. Two signs of it:

- **A little too slow:** the sound takes longer to play than it lasts.
  join.py warns from half a second.
- **Much too slow:** the card runs dry, stops, and starts again when it has
  enough. The film then has silences of about half a second that nobody
  meant. join.py can't know what you meant, so tell it how many sounds
  there should be: `SOUNDS=1` for a piece of music.

If it's too slow, lower the sample rate in the guest's player: timidity
took 56 % of an emulated 486 at 44,100 Hz, and 26 % at 22,050. And leave the
computer to itself: another build beside the guest makes it slower.

## Loudness

A program at full volume can still be quiet: timidity playing Mozart on an
emulated AC97 reached 28 % of what a file can hold. So join.py makes the
sound louder, until one of two limits:

- **The loudest moment is 1 dB under the maximum.** That's the limit for
  most music.
- **The whole is at -14 LUFS**, a measure of how loud people find it, silences
  left out. A long steady tone with the same loudest moment as a piece of
  music is much louder: 13 LUFS, for two films made here. -14 is the level
  that YouTube turns louder films down to.

`--gain 0` leaves the sound as it was.

## Hands

A person types, moves the mouse and listens. `film/hands.sh` does it from
the host, through QEMU's monitor:

    cat > hands.sh << 'X'
    lab=$PWD
    . film/hands.sh
    wait_for 100 console_says "== ready"
    hide_pointer
    type_text "mozart play k331"
    press ret
    wait_for 20 sound_plays
    wait_for 300 sound_stops
    X
    film/film.sh film.mp4 -w "sh hands.sh" -m ...

`sound_plays` watches the sound's file from outside. A test inside a guest
often reads `/proc/asound/card0/pcm0p/sub0/status` for it, and kernels built
without `CONFIG_SND_VERBOSE_PROCFS`, like tcl-core-560z's, don't have that.

One look can't tell the end of a piece. In a guest that is too slow, the
card stops for a moment in the middle, and a film that ends there is cut
short. So `sound_stops` waits for 5 seconds without sound. Inside a guest,
do the same: look once a second, and count five looks in a row without
`RUNNING`.

The guest here needs a console on its serial port and a line `== ready` of
its own. Lines that start with `== ` also become chapters.

What to know about keys and pointers:

- **Keys go to one place.** On the text screen, that's the shell. Once X
  runs, it takes the keyboard, and the shell gets nothing more. So start a
  terminal in X, or start X and the program with one line:
  `Xvesa -br & sleep 3; DISPLAY=:0 my-program`.
- **Without a window manager, X gives the keys to the window under the
  pointer.** Hide the pointer in a corner, and a terminal that doesn't
  reach that corner hears nothing. Type first.
- **Xvesa shows a pointer from the start**, in the middle of the screen.
  `hide_pointer` pushes it into the corner, where only its tip shows.
- **Xvesa ignores a mouse that starts with big steps.** It guesses the kind
  of mouse from the first moves. With steps of 100 or of 60, the pointer
  never moved; with steps of 30, it did.
- **QEMU queues the keys.** It waits after each key goes down and after each
  comes up. A script that doesn't wait as long hides the pointer, or
  takes its picture, before the text has arrived.
- **40 keys a second arrive whole, 80 don't:** some were lost, and Shift
  stayed down for all that followed.

## Several guests, side by side

    PEERS=2 film/film.sh film.mp4 -m 486 KERNEL INITRD PROBE

`make qemu-video-peers` does it for a repository's test. One film shows what
one computer does and what the others see of it. They're in step, because
this computer took all the pictures with one clock. It starts with the last
guest that reaches `FROM`, and stops with the first that reaches `TO`. Put a
`tcz_peers_wait` just before the line that `FROM` names (docs/network.md).

With a sound card (`-p` or `-c` after the film's name, `QEMU_PEERS_AUDIO` in
a Makefile), the film also has what each guest played. A guest's sound comes
from the side where its screen is: of two guests, guest 1 is on the left, and
guest 2 on the right. With cables (`-c`), each of two guests can also record
what the other plays: docs/sound.md.

    PEERS=2 film/film.sh film.mp4 -c -m 486 KERNEL INITRD PROBE

**The kernel writes on the screen too**, in the middle of what your test
shows. `sudo dmesg -n 3` in the guest keeps all but errors away.

## What it costs

- **The guest stops for about 5 ms** at each picture, while QEMU writes it.
  A test that measures its own speed should run without a film.
- **Pictures are small**, a few KB for a screen with flat colours. A test of
  90 seconds made 4 MB of them.
- **The speed is this emulation's**, neither a real 486's nor always the
  same.
