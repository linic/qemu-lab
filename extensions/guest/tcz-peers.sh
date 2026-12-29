#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: 2026 linic <linic@hotmail.ca>

# Functions for a test on several guests at once (boot/peers.sh). Each guest
# runs the same script, which tells them apart by their numbers. The test
# reads this file:
#
#   . /mnt/sda/tcz-peers.sh
#   echo "I'm $(tcz_peer_ipv4 "$TCZ_PEER"), guest $TCZ_PEER of $TCZ_PEERS"
#   foo --listen 7000 > /tmp/foo.log 2>&1 &
#   tcz_peers_wait listening || exit 1   # every guest's foo is up
#   foo --send "$(tcz_peer_ipv4 2)" 7000 ...
#   tcz_peers_wait done                  # nobody powers off too soon
#
# TCZ_PEER (this guest, from 1) and TCZ_PEERS (how many) are empty in a test
# with one guest. Guest N is 10.0.50.N/24, and fd50::N/64 once the kernel
# has IPv6: run.sh adds it when the ipv6 module loads
# (ipv6-netfilter-KERNEL.tcz among the test's extensions), and
# TCZ_PEERS_IPV6 is "yes" then, empty otherwise. run.sh has already waited
# for every guest and pinged each, so the network is up when the test starts.
#
# The waits go through the host, like the keys (tcz-keys.sh, which this
# reads). When a guest's test ends without reaching the point, passed or
# failed, the others' wait fails at once, not at the time limit.
#
# Each function prints what it did, indented, and returns 0 when it worked.

# shellcheck source=/dev/null
. "${LAB:-/mnt/sda}/tcz-keys.sh"

TCZ_PEER=${TCZ_PEER:-}
TCZ_PEERS=${TCZ_PEERS:-}
TCZ_PEERS_IPV6=${TCZ_PEERS_IPV6:-}

# tcz_peer_ipv4 N: guest N's IPv4 address, 10.0.50.N.
tcz_peer_ipv4()
{
  echo "10.0.50.$1"
}

# tcz_peer_ipv6 N: guest N's IPv6 address, fd50::N (N in hexadecimal,
# as an address writes it; the same as decimal up to 9).
tcz_peer_ipv6()
{
  printf 'fd50::%x\n' "$1"
}

# tcz_peers_wait NAME [SECONDS]: wait until every guest has called
# tcz_peers_wait NAME (letters, digits, ".", "_", "-"), up to SECONDS
# (1200 by default; a slow guest's whole boot can be in between, and
# the test's own timeout stops it anyway).
tcz_peers_wait()
{
  if [ -z "$TCZ_PEER" ]; then
    echo "  (tcz_peers_wait: this guest is alone: boot/peers.sh boots several)"
    return 1
  fi
  tcz_keys_request "peers-wait $1" "${2:-1200}" || return 1
  echo "  (all $TCZ_PEERS guests at '$1')"
}
