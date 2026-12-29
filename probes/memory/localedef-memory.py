#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
"""How much memory localedef needs to compile a locale.

Runs localedef inside ROOT (a chroot of the product's build root, so
its own glibc and locale sources are used) once for each LOCALE, and
prints the most memory the run held at once: the kernel's ru_maxrss
for the finished child, read with getrusage. getrusage gives the
largest of all children so far, so each locale gets its own child
Python process, to keep the numbers apart. Needs root (chroot).

usage: probes/memory/localedef-memory.py ROOT LOCALE [LOCALE ...]
  LOCALE is SOURCE.CHARMAP, as in C.UTF-8 or en_US.UTF-8.
"""
import resource
import subprocess
import sys
import time


def measure(root, locale):
    """Compile LOCALE in a child, then print its peak memory."""
    source, charmap = locale.split(".", 1)
    started = time.time()
    subprocess.run(
        ["chroot", root, "/usr/bin/localedef", "--no-archive",
         "-i", source, "-f", charmap, "/tmp/localedef-memory-" + locale],
        check=True)
    peak_kb = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
    print(f"{locale}: {peak_kb} kB at most, {time.time() - started:.1f} s")


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    root = sys.argv[1]
    if len(sys.argv) == 3:
        measure(root, sys.argv[2])
        return
    # One child per locale (see the module's docstring).
    for locale in sys.argv[2:]:
        subprocess.run([sys.executable, "-I", __file__, root, locale], check=True)


if __name__ == "__main__":
    main()
