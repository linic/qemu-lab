#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: 2026 linic <linic@hotmail.ca>

# Functions for a test that types on the emulated computer's keyboard, as a
# person would, and takes pictures of its screen from outside: for a
# program on the text console or the framebuffer (boot code vga=788), and
# for any screen at all. (xkeys, keys/xkeys.c, is for a window of X.) The
# test reads this file:
#
#   . /mnt/sda/tcz-keys.sh
#   tcz_console_ready || exit 1
#   tcz_type "foo --console > /tmp/foo.log 2>&1"
#   tcz_keys ret
#   ...
#   tcz_screendump foo-started
#   tcz_keys esc s:1500
#
# The keys go to whatever has the keyboard, as on a real computer: at the
# start, tty1, where Tiny Core has logged tc in, at a prompt; a program
# started there gets them next; once X runs, X does. A program typed at
# tty1's prompt runs there, not under the test's own shell: the test learns
# what it did from the files it writes (a log, as above).
#
# How: each function writes a line on the second serial port, /dev/ttyS1,
# and waits for the answer. boot/requests.sh, on the host, reads it and
# presses the keys: about 5 a second. The kernel gets them as from a real
# keyboard, in any mode, a game's raw key codes included.
#
# Each function prints what it did, indented, and returns 0 when it worked.
# Its own variables start with tcz_, so it doesn't change the test's.

TCZ_ARTIFACTS=${TCZ_ARTIFACTS:-/tmp/tcz-artifacts}
TCZ_KEYS_PORT=/dev/ttyS1

# tcz_keys_request REQUEST [SECONDS]: writes it, prints the answer.
# Returns 0 on "ok". Waits SECONDS for the answer (600 by default).
# The port is opened once, read-write on descriptor 8, for the rest of
# the test. guest/tcz-peers.sh uses it too.
tcz_keys_request()
{
  if [ -z "${tcz_keys_open:-}" ]; then
    if ! grep -q "^LAB_ASK=$TCZ_KEYS_PORT" /lab/settings 2> /dev/null || [ ! -w "$TCZ_KEYS_PORT" ]; then
      echo "  (nobody listens on $TCZ_KEYS_PORT: this isn't a guest of boot/qemu.sh, or it's an interactive one)"
      return 1
    fi
    exec 8<> "$TCZ_KEYS_PORT"
    tcz_keys_open=yes
  fi
  printf '%s\n' "$1" >&8
  # Busybox's read -t: an answer in 10 minutes, or the host isn't
  # there (a long text types at about 5 characters a second).
  # shellcheck disable=SC3045 # busybox ash has read -t
  if ! IFS= read -r -t "${2:-600}" tcz_keys_answer <&8; then
    echo "  (no answer from the host to: $1)"
    return 1
  fi
  [ "$tcz_keys_answer" = ok ] && return 0
  echo "  ($tcz_keys_answer)"
  return 1
}

# tcz_keys KEY[:HOLD]...: press each KEY, QEMU's name for it (ret, esc,
# spc, tab, backspace, up, down, f1, a, 1, minus; keys together joined
# by "-": shift-a, ctrl-c, ctrl-alt-f2), or X's, as xkeys takes it
# (Return, Escape, Control+c: keys.tsv has the names that
# differ), held HOLD milliseconds (100 by default: a game that
# reads which keys are down may need more). A name QEMU doesn't know
# fails, with QEMU's words, and the keys after it aren't typed.
tcz_keys()
{
  for tcz_key in "$@"; do
    tcz_keys_request "key $tcz_key" || return 1
  done
  echo "  (keys: $*)"
}

# tcz_type TEXT: type TEXT, each character with its key on a US
# keyboard (shift where it takes one), no Return: tcz_keys ret after.
# ASCII only. A newline can't be in TEXT; a tab can.
tcz_type()
{
  case $1 in
    *'
'*) echo "  (tcz_type: no newline in the text; tcz_keys ret types Return)"; return 1 ;;
  esac
  tcz_keys_request "text $1" || return 1
  echo "  (typed: $1)"
}

# tcz_screendump NAME: QEMU's picture of the emulated screen, as its
# graphics card shows it (the text console, the framebuffer, X), into
# NAME.png among the test's artifacts on the host. NAME: letters, digits, ".", "_" and "-". The host
# writes it straight into its copy, so it's there even if the test
# hangs afterwards. The guest can't see it.
tcz_screendump()
{
  tcz_keys_request "screendump $1" || return 1
  echo "  (screen: $1.png)"
}

# tcz_console_ready [SECONDS]: wait (30 s by default) until tc's shell
# on tty1 is there to take keys: Tiny Core logs tc in on tty1 at the
# end of its boot, about when this test starts.
tcz_console_ready()
{
  tcz_waited=0
  while [ "$tcz_waited" -lt "${1:-30}" ]; do
    # A shell whose terminal is tty1 (/proc/PID/fd/0), owned by tc.
    for tcz_fd in /proc/[0-9]*/fd/0; do
      [ "$(readlink "$tcz_fd" 2> /dev/null)" = /dev/tty1 ] || continue
      tcz_pid=${tcz_fd#/proc/}
      tcz_pid=${tcz_pid%%/*}
      case $(cat "/proc/$tcz_pid/comm" 2> /dev/null) in
        sh | ash | bash)
          # Its prompt drawn: a moment more.
          sleep 1
          echo "  (tc's shell on tty1 after $tcz_waited s)"
          return 0
          ;;
      esac
    done
    sleep 1
    tcz_waited=$((tcz_waited + 1))
  done
  echo "  (no shell on tty1 after $tcz_waited s)"
  return 1
}
