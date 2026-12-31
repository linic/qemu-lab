#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: 2026 linic <linic@hotmail.ca>
#
# In the guest, as the user tc: test extensions. extensions/probe.sh puts
# this together, and boot/qemu.sh runs it:
#
#   /mnt/sda/run.sh          this file
#   /mnt/sda/tcz-test.env    the names and settings below
#   /mnt/sda/extensions/     the .tcz files and every dependency, each with
#                            its .dep file
#   /mnt/sda/test/           the test's folder
#   /mnt/sda/tcz-x.sh        functions for a test with windows: Xvesa,
#                            screenshots
#   /mnt/sda/tcz-keys.sh     keys typed from outside, pictures of the screen
#   /mnt/sda/tcz-peers.sh    for a test on several guests: addresses, meeting
#                            points
#   /mnt/sda/tcz-sound.sh    for a test that plays or records: the mixer
#   /mnt/sda/keys.tsv        X's and QEMU's names for keys, for xkeys
#   /mnt/sda/artifacts/      files the test leaves for you
#
# 1. Prints what machine this is: Tiny Core's release, processor, memory.
# 2. Loads each extension with "tce-load -i", the way a person loads one
#    they downloaded. tce-load finds the dependencies through the .dep
#    files, in the same folder, and runs each start-up script. Then the
#    extensions that only the test needs. With TCZ_LOAD=no, loads nothing.
# 3. Checks that the programs of every loaded extension find the shared
#    libraries they need: a missing one fails the test for an extension
#    under test, and is a warning for its dependencies.
# 4. On one of several guests: says its addresses, adds IPv6's if the ipv6
#    module loads, waits for every guest, and pings each other one.
# 5. Runs the test. Its exit status is the result.
#
# The test sees:
#   TCZ_EXTENSIONS, TCZ_TEST_DEPS   what was loaded (or not, with TCZ_LOAD=no)
#   TCZ_NAME, TCZ_VERSION           the first extension, and its version if
#                                   it was given
#   TCZ_ALONE                       the extension, when it is tested without
#                                   the others made with it
#   TCZ_ARTIFACTS                   where to leave files
#   TCZ_PEER, TCZ_PEERS             this guest's number, and how many
#   any other                       that probe.sh was given with -v
#
# The disk belongs to root: write in /tmp, $HOME or $TCZ_ARTIFACTS.
# busybox's sh: no bash.

set -u
cd "$LAB" || exit 1
# Written by extensions/probe.sh, on the host. "set -a" exports what is set
# until "set +a", so that the test also gets the variables of its own
# (probe.sh -v), whose names aren't known here.
set -a
# shellcheck source=/dev/null
. ./tcz-test.env
set +a
TCZ_TEST_DEPS=${TCZ_TEST_DEPS:-}
TCZ_ALONE=${TCZ_ALONE:-}
TCZ_VERSION=${TCZ_VERSION:-}
TCZ_ARTIFACTS=$LAB_ARTIFACTS
TCZ_PEER=$LAB_PEER
TCZ_PEERS=$LAB_PEERS
# Where xkeys finds X's names for QEMU's.
TCZ_KEYS_TABLE=$LAB/keys.tsv
export TCZ_NAME TCZ_VERSION TCZ_EXTENSIONS TCZ_TEST_DEPS TCZ_ALONE TCZ_TEST_SCRIPT TCZ_LOAD TCZ_ARTIFACTS \
  TCZ_PEER TCZ_PEERS TCZ_KEYS_TABLE

echo "== machine"
# shellcheck source=/dev/null
(. /etc/os-release && echo "Tiny Core $VERSION_ID, kernel $(uname -r)")
grep -m 1 'model name' /proc/cpuinfo | sed 's/^model name[[:space:]]*: /CPU: /'
flags=" $(grep -m 1 '^flags' /proc/cpuinfo | cut -d : -f 2) "
printf 'CPU has:'
for flag in cmov mmx sse sse2; do
  case $flags in
    *" $flag "*) printf ' %s' "$flag" ;;
    *) printf ' -%s' "$flag" ;;
  esac
done
echo
free -m

if [ -n "$TCZ_ALONE" ]; then
  echo "== $TCZ_ALONE alone: only what its .dep brings is on this disk"
fi
# What step 2 loads: everything, or with TCZ_LOAD=no nothing.
# The script then loads them itself, where a person can see it (typed
# on the console with tcz-keys.sh, say); they stay in
# /mnt/sda/extensions, and their names in TCZ_EXTENSIONS and
# TCZ_TEST_DEPS. The library check (3) is left out: it reads what's
# loaded, and nothing is yet.
load=$TCZ_EXTENSIONS
load_test_deps=$TCZ_TEST_DEPS
if [ "$TCZ_LOAD" = no ]; then
  echo "== nothing loaded (TCZ_LOAD=no): $TCZ_EXTENSIONS${TCZ_TEST_DEPS:+ $TCZ_TEST_DEPS} are in $LAB/extensions for the test"
  load=""
  load_test_deps=""
fi
[ -n "$load" ] && echo "== tce-load -i $load"
for ext in $load; do
  if ! tce-load -i "$LAB/extensions/$ext.tcz"; then
    echo "FAILED: tce-load -i $ext.tcz"
    exit 1
  fi
done
free -m

# What only the test needs, after the extensions under test, so that their
# own .dep files are what loaded their dependencies above.
if [ -n "$load_test_deps" ]; then
  echo "== tce-load -i $load_test_deps (for the test)"
  for ext in $load_test_deps; do
    if ! tce-load -i "$LAB/extensions/$ext.tcz"; then
      echo "FAILED: tce-load -i $ext.tcz"
      exit 1
    fi
  done
fi

# Every program and library in every loaded extension (each mounted
# at /tmp/tcloop/<extension>) should find the shared libraries it
# needs. Tiny Core's ldd runs the dynamic loader with
# LD_TRACE_LOADED_OBJECTS=1, which lists them ("libx.so.1 => not
# found") without running the program. A static program needs none and
# has no dynamic loader: glibc 2.42's says so, and 2.44's crashes. So it
# isn't asked.
#   - In an extension under test, a missing library means that its
#     .dep file forgot an extension: that fails the test.
#   - In a dependency, it's a gap in that dependency's packaging: a
#     warning. It only matters if the extension uses that file, and then
#     the test, which runs it, fails too.

# elf_kind FILE: "dynamic", "static", or nothing if it isn't an ELF file.
# A program that needs the dynamic loader has a segment of type 2
# (PT_DYNAMIC) in the table after the file's header. One od and one awk for
# each file: readelf would say it too, but it's in binutils.tcz.
elf_kind()
{
  od -A n -v -t x4 -N 1024 "$1" 2> /dev/null | awk '
    { for (i = 1; i <= NF; i++) word[n++] = $i }
    function digit(text, at) { return index("0123456789abcdef", substr(text, at, 1)) - 1 }
    END {
      if (word[0] != "464c457f") exit          # 7f E L F, read as one number
      if (substr(word[1], 8) == "2") {         # 64-bit
        start = 16; size = 14; count = word[14]; usual = (word[8] == "00000040")
      } else {
        start = 13; size = 8; count = word[11]; usual = (word[7] == "00000034")
      }
      count = 16 * digit(count, 7) + digit(count, 8)
      # A table elsewhere, or longer than what was read: let ldd say.
      kind = (usual && start + count * size <= n) ? "static" : "dynamic"
      for (i = 0; i < count; i++) if (word[start + i * size] == "00000002") kind = "dynamic"
      print kind
    }'
}

check_libraries()
{
  echo "== shared libraries of the loaded extensions"
  # Only programs and libraries: files with the owner's execute bit
  # or named like a shared library. Reading every file's first bytes costs a few processes per
  # file, which on an emulated 486 is minutes per thousand files: an
  # extension of HTML documentation (one has 68,000 files)
  # would take the test past its timeout. An ELF file with neither is
  # one no program loads (an object file, a kernel module).
  find /tmp/tcloop -type f \( -perm -100 -o -name '*.so' -o -name '*.so.*' \) > /tmp/tcz-files
  missing=""
  warnings=""
  elf_files=0
  static_files=0
  while read -r file; do
    kind=$(elf_kind "$file")
    [ -n "$kind" ] || continue
    elf_files=$((elf_files + 1))
    if [ "$kind" = static ]; then
      static_files=$((static_files + 1))
      continue
    fi
    path=${file#/tmp/tcloop/}
    extension=${path%%/*}
    for library in $(ldd "$file" 2> /dev/null | awk '/=> not found/ { print $1 }'); do
      line="
    $extension: /${path#*/} needs $library"
      case " $TCZ_EXTENSIONS " in
        *" $extension "*) missing="$missing$line" ;;
        *) warnings="$warnings$line" ;;
      esac
    done
  done < /tmp/tcz-files
  if [ -n "$warnings" ]; then
    echo "warning: libraries missing in dependencies (their packaging):$warnings"
  fi
  if [ -n "$missing" ]; then
    echo "FAILED: libraries missing in the extensions under test (add what provides them to the .dep):$missing"
    exit 1
  fi
  echo "ok: $elf_files ELF files in $(find /tmp/tcloop -mindepth 1 -maxdepth 1 | wc -l) loaded extensions checked, $static_files of them static"
}
if [ "$TCZ_LOAD" = no ]; then
  echo "== shared libraries: not checked, nothing is loaded yet (TCZ_LOAD=no)"
else
  check_libraries
fi

if [ -n "$TCZ_PEER" ]; then
  echo "== network: guest $TCZ_PEER of $TCZ_PEERS"
  # shellcheck source=/dev/null
  . ./tcz-peers.sh
  ifconfig eth0 | sed -n 's/^ *\(inet addr:[^ ]*\).*/\1/p'
  # IPv6, when the kernel can: Tiny Core 17.1's is a module, in
  # ipv6-netfilter-KERNEL.tcz. The address waits for its
  # duplicate check (about a second) before it can be used.
  TCZ_PEERS_IPV6=""
  sudo modprobe ipv6 2> /dev/null
  if [ -e /proc/net/if_inet6 ]; then
    # Busybox's ifconfig: Tiny Core has no ip (iproute2 is an
    # extension). /proc/net/if_inet6's fifth column is the address's
    # flags, 40 while it's tentative.
    if sudo ifconfig eth0 add "$(tcz_peer_ipv6 "$TCZ_PEER")/64"; then
      waited=0
      while awk '$6 == "eth0" && $5 ~ /[4-7cdef].$/ { found = 1 } END { exit !found }' /proc/net/if_inet6 \
        && [ "$waited" -lt 20 ]; do
        sleep 1
        waited=$((waited + 1))
      done
      TCZ_PEERS_IPV6=yes
      ifconfig eth0 | sed -n 's/^ *\(inet6 addr: [^ ]*\) *Scope:Global.*/\1/p'
    else
      echo "warning: couldn't add $(tcz_peer_ipv6 "$TCZ_PEER") to eth0: IPv4 only"
    fi
  else
    echo "IPv4 only (no ipv6 module: ipv6-netfilter-KERNEL.tcz has it)"
  fi
  export TCZ_PEERS_IPV6
  # Every guest here, then each answers a ping: the network works
  # before the test starts.
  tcz_peers_wait network || { echo "FAILED: the guests didn't all get their network"; exit 1; }
  other=1
  while [ "$other" -le "$TCZ_PEERS" ]; do
    if [ "$other" -ne "$TCZ_PEER" ]; then
      for address in "$(tcz_peer_ipv4 "$other")" ${TCZ_PEERS_IPV6:+"$(tcz_peer_ipv6 "$other")"}; do
        if ping -c 1 -W 5 "$address" > /dev/null 2>&1 || ping -c 2 -W 10 "$address" > /dev/null 2>&1; then
          echo "ok: guest $other answers at $address"
        else
          echo "FAILED: guest $other doesn't answer a ping at $address"
          exit 1
        fi
      done
    fi
    other=$((other + 1))
  done
fi

[ -n "$TCZ_TEST_SCRIPT" ] || { echo "== no test of its own: they load, and find their libraries"; exit 0; }
echo "== test/$TCZ_TEST_SCRIPT"
cd "$LAB/test" || exit 1
# Without its executable bit, the script's first line (#!) isn't read.
[ -x "./$TCZ_TEST_SCRIPT" ] || exec sh "./$TCZ_TEST_SCRIPT"
exec "./$TCZ_TEST_SCRIPT"
