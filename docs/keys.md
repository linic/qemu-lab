# Keys, clicks and pictures

A test presses keys and looks at the screen, as a person would. The lab has
three ways, because the keys can enter at three places:

| | Runs | The keys go to | For |
|---|---|---|---|
| `tcz_keys`, `tcz_type` | in the guest | the emulated keyboard, so whatever has it | a program on the console, a game that reads the keyboard itself |
| `xkeys` | in the guest | one window of X, found by its name | a program with a window, and clicks |
| `film/hands.sh` | on this computer | the emulated keyboard and mouse | a film, where the guest shouldn't know that it's watched |

With the first two, a test is one script, which knows when to press what.
With the third, one script runs in the guest and another beside it, and
they keep in step by what the guest prints.

## On the console: tcz-keys.sh

    . /mnt/sda/tcz-keys.sh
    tcz_console_ready || exit 1         # tc's prompt on tty1, up to 30 s
    tcz_type "foo --console > /tmp/foo.log 2>&1"
    tcz_keys ret
    tcz_screendump foo-started          # artifacts/foo-started.png
    tcz_keys s:1500 esc                 # s held for 1.5 s, then Escape

The test itself doesn't run on tty1. So it learns what the typed program did
from what that writes, like the log above, and waits for its lines.

| Function | What |
|---|---|
| `tcz_console_ready [SECONDS]` | wait for tc's shell on tty1 |
| `tcz_type TEXT` | type ASCII text as on a US keyboard, without Return |
| `tcz_keys KEY[:HOLD]...` | press keys, each for 100 ms or HOLD |
| `tcz_screendump NAME` | QEMU's picture of the screen: text, framebuffer or X |

Each returns when it's done, about 5 keys a second. A key that QEMU doesn't
know makes it fail, with QEMU's words, and so does a character that isn't on
the keyboard. Nothing is typed by halves without a word.

How: the function writes `key ret` on the guest's second serial port, where
`boot/requests.sh` reads it on the host. That passes it to QEMU's control
socket and sends the answer back. The key comes out of the emulated PS/2
keyboard, so the kernel sees what a person's typing would give, in every
keyboard mode.

## In a window: xkeys

xkeys finds a window by its name and sends it key presses, text and clicks:

    xkeys -d 500 foo Return "text:hello" Control+s
    xkeys foo click:120,80 click:30,40:3
    xkeys foo down:10,10 move:200,150 up:200,150      # a drag
    xkeys foo a:1500                                  # a held for 1.5 s

`keys/xkeys.c` starts with all of its actions. It needs no window manager
and no X extension. It exists because Tiny Core 17.x's xdotool ends with
"Segmentation fault" on Xvesa, at every command.

Ask for it, and it's beside your test script:

    extensions/probe.sh -x -n Xvesa -t test/run.sh out/probe foo.tcz

Then `./xkeys foo Return` in the script. With make, that's
`TEST_XKEYS = yes`.

The first time, `keys/build.sh` compiles it, in a minute: it boots a Tiny
Core, loads its gcc there and takes the program back. So it's linked with
the libX11 that it will meet, and this computer needs no 32-bit compiler.
It stays in `cache/xkeys/`. The script compiles another small X program too:
`keys/build.sh my-tool.c`.

The events come from a program, and a few programs ignore those on purpose
(X marks them as sent). Then use `tcz_keys`: once X runs, it has the
emulated keyboard, and gives the keys to the window under the pointer.

## From outside: hands.sh

docs/film.md has it, with what to know about pointers in Xvesa.

## One name for a key

X says `Return`, `Escape` and `Control+c`. QEMU says `ret`, `esc` and
`ctrl-c`. All three ways take either: `keys/keys.tsv` is the table of the
names that differ, X's then QEMU's:

    Return     ret
    Escape     esc
    Prior      pgup

A key with one name (`a`, `1`, `minus`) needs no line. To add one: X's name
is what `xev` prints, and QEMU's is in the list `QKeyCode` of its
`qapi/ui.json`. The first line with a name wins.

xkeys has one ambiguity: `up` is the arrow, and `up:X,Y` a mouse button
that is released.

## Pictures

| | From | Shows |
|---|---|---|
| `tcz_screendump` | QEMU's graphics card | anything on the screen, X or not |
| `tcz_screenshot` (docs/extensions.md) | X itself | X only, with no help from the host |
| `screen.png` | QEMU, when the time runs out | what a program that hung was showing |

A screenshot is written to the disk at once, so it survives a test that
hangs later.
