# Why it works this way

Each choice with its reason and what it costs. The end of the page lists
what is easy to break.

## What the lab is for

**Tiny Core only.** Everything here may count on `core.gz`, tc, `tce-load`
and `/opt/bootlocal.sh`. A lab for any Linux would need a second way to do
each of these, and a reader would have to tell the two apart in every
script. The cost: another system needs another lab, though
`boot/qemu.sh -s first` still boots any kernel whose initramfs has a shell.

**A folder of files is all that it asks for.** `extensions.mk` takes a
folder with `.tcz` files, `core.mk` one with a `vmlinuz` and a `core.gz`.
How they were built stays the other repository's business, and it can change
that without a change here. The cost is a few lines in its Makefile, which
say where the folder is.

**It downloads and resolves by itself.** `tinycore/` gets the system and the
extensions, and follows the `.dep` files. So a clone of the lab is enough to
test an extension. The cost: whoever builds extensions usually has a script
that follows `.dep` files too.

**The commands in the guest are called tcz-something**, `tcz_keys`,
`$TCZ_ARTIFACTS`. They belong to the test of an extension, and `lab_` and
`$LAB_` to any probe. The names are what test scripts in many repositories
use, so changing one breaks them.

**Shell, not a program.** Most of the lab is one QEMU command, which you can
copy and run by hand, and the guest's half has to run where there is only
`sh`. Python appears where bytes have to be counted: sound.

## Booting

**Emulation, never KVM.** With KVM this computer's processor runs the code,
SSE included, and a test on a "486" proves nothing. `-accel` is refused in
`-x`. The cost is speed: seconds become a minute.

**The official kernel and core.gz**, by default, pinned by their sha256. A
container can't stand in for them: it runs on this computer's kernel and
processor, and has no loop mounts, so its `tce-load` isn't the real one.

**A machine is a file.** A run can be repeated by its name, and a new
machine is a copy with a few values changed. One value can be changed for
one run from the environment.

**The probe starts from `/opt/bootlocal.sh`, as tc.** That is where a
person's own commands go in Tiny Core, after all of its start-up, and
`tce-load` refuses root. `-s first` is for a question to the kernel alone.

**One disk for the way in and the way out.** `mke2fs -d` and `debugfs` need
no root and no mount. The results keep one layout whoever boots, so what
reads them (a film, a check) works after any boot.

**No network unless asked.** A test can't depend on a server being up, the
second run works offline, and what was tested is what was on the disk.

**The time limit is generous** and measures this computer, not the guest. At
the end of it, QEMU takes a picture of the screen, which shows what a
program that hung was doing.

**`console=` is refused** among the boot codes: the lab needs the serial
console for the log and for a film's chapters.

**The screen is init's console, and the serial port is the kernel's.** When
busybox's init finds a serial port at `/dev/console`, it sets `TERM=vt102` for
every program, those on the screen too. A vt102 has no Page Down and no F10
as today's keyboards send them, so a program could fail here and work on a
real computer, where `TERM` is `linux`. The cost: Tiny Core's start-up
messages are on the screen, and not in `serial.log`. `probes/core/core.sh` and
`probes/nfs/nfs.sh` read them there, so they boot with
`CONSOLE=/dev/ttyS0`.

## Testing an extension

**The library check is strict for the extensions under test, and a warning
for the others.** Your `.dep` is yours to fix. Being strict with Tiny Core's
own would fail tests for programs that nobody runs: `pcre21042.tcz` has a
`pcre2grep` that needs libraries it doesn't bring.

**What only the test needs is loaded last.** Then a `.dep` that forgets it
fails at the load or at the library check, as it would for a person.

**`TEST_ALONE` boots once for each extension.** With all of them loaded, one
hides what another's `.dep` forgets, and `tce-load` can't unload. The cost
is a boot for each.

**`make qemu-boot` builds nothing.** An extra boot is about what was just
tested. If it built, the files could differ from those.

**Settings, not more targets.** `TEST_SCRIPT` or `QEMU_CPU` on the command
line changes any of the boots, so there's no target for each combination.

## Keys and pictures

**The guest asks for its keys.** One script then holds the whole test. The
requests go over a second serial port, because answers on the first would
mix with what the test prints. Other ways in were worse: `uinput` needs a
module and a compiled tool, and `TIOCSTI` is off since Linux 6.2 and pushes
characters, not keys.

**Keys go through QMP, pictures through the monitor.** QMP answers each
command once, in a fixed form, so a wrong key is noticed. A picture's answer
isn't needed.

**One table for the names of keys**, a file that both the host and xkeys
read, because two lists drift apart.

**xkeys is compiled in Tiny Core, by the lab.** Then no repository that uses
it needs a rule, an image or a compiler for it. The cost is a minute, once,
and about 100 MB of downloads for gcc and its dependencies.

**It isn't xdotool**, because Tiny Core 17.x's xdotool crashes on Xvesa.

## Films

**From outside.** QEMU gives the picture of its screen, so the guest needs
nothing for it, and the program under test doesn't know.

**`boot/qemu.sh` doesn't film or type.** It runs a command beside the guest,
and `film/` is such a command. Boots stay simple, and another idea needs no
change there.

**The recording has everything, and the film a part.** Another start,
another end or another crop takes seconds, without a boot.

**As many pictures as were taken.** `film/record.py` writes down how many a
second it was asked for, and the film has that many, at equal distances. Every
player understands that. Pictures shown for as long as each one lasted would
save the rare copy, but not every player shows such a film well.

**One clock.** Every picture, every look at the sound and every guest are
timed by this computer's clock. That's what puts the sound at its place and
two guests in step.

**A steady tone isn't as loud as it could be.** The sound is raised to a
level that people find comfortable, not only to the largest number that fits:
docs/film.md, "Loudness".

## Sound

**A PulseAudio of the test's own joins the cards.** QEMU has no cable of its
own between two guests. ALSA's loopback needs a kernel module and root, and
the desktop's PulseAudio would mix other sounds in. The cost is two packages
on this computer, for whoever records.

**A cable's recording looks like QEMU's own `wav` file**, without the
silences. So `film/heard.sh`, the films and the hands have one kind of file
to read.

**Exactly two guests are wired.** With more, each would hear a mix, which has
to be resampled, and the samples would no longer arrive as they were played.
Films take the sound of any number of guests.

**A guest can't be fed a file from outside.** Playing it in the guest, which
then hears itself, does the same, and the test knows when it starts.

## Several guests

**A multicast socket on this computer.** Any number of guests share it, with
no root and no bridge, and nothing leaves the computer. QEMU's other sockets
join exactly two, and its NAT gives each guest a network of its own.

**Meeting points, not sleeps.** A pause that is long enough on one computer
is too short on another.

## Sharing the lab

**A submodule for who uses the make targets, a copy for who only boots.**
The first changes with the lab and is updated by a commit.
`tools/export.sh` makes the second, for a repository that has to build
without another clone. The copy names its commit and holds checksums, so a
change made in it is noticed.

## Easy to break

Each of these comes from something that failed.

- **No folder `tce/` on the disk.** Tiny Core takes it for its own at boot.
- **The test's output goes straight to a file**, not through a pipe. A
  program that the test left running would hold a pipe open until the time
  runs out.
- **`exit status:` is read from the last such line**, since a test can print
  one of its own.
- **QEMU's pipes are opened for reading and writing** (`exec 3<>`). Opening
  one only for writing waits forever once QEMU has ended.
- **Somebody has to read the monitor's answers.** Thousands of pictures fill
  the pipe at 64 KB, and QEMU then waits.
- **QMP refuses everything until `qmp_capabilities`** is sent.
- **The second serial port is raw, without echo.** Otherwise the guest sends
  each answer back as a request.
- **A failed request mustn't end `boot/requests.sh`.** The guest would wait
  for its answer until the time runs out.
- **dash's `echo` turns `\t` into a tab.** What the guest sends is printed
  with `printf '%s'`.
- **BusyBox has no `ip`** in Tiny Core: addresses go through `ifconfig`.
- **ffmpeg's concat list ignores the last picture's duration.** `film/join.py`
  holds it with `tpad` and cuts with `-t`.
- **ffmpeg starts a graph of several inputs again when one changes size**,
  as a screen does when X starts. So each guest becomes a film first.
- **`debugfs rdump` warns that it can't change owners**, and copies the
  files all the same. Look for the files, not at the status.
- **An empty screen isn't a small picture.** 800x600 of black is 6 KB, a
  simple window 10.5 KB, and Xvesa's own pattern 10 KB. `tcz-x.sh` compares
  with the empty screen instead.
- **A variable for one make target also reaches what it depends on:**
  docs/in-a-repository.md, "A boot with other settings".
- **Measure the processors again after a QEMU upgrade:**
  `probes/cpu/cpu.sh`.
