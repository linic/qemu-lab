#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# A guest that believes it's on the internet, and only reaches servers
# that this script runs. That is how to test a program that downloads (an
# installer, an updater, a mirror's client): with the site's real name, on
# port 80, whatever the real site does today, and including answers that a
# real site would never give.
#
#   guest: http://SITE/ -> /etc/hosts says 10.0.2.100
#     -> QEMU's guestfwd starts relay.py for each connection
#     -> a web server on this computer, on a port that needs no root
#
# restrict=on closes every other way out of the guest. For HTTPS the guest
# also has to trust a certificate authority of the test's own:
# docs/network.md says more.
#
# usage: probes/network/fake-server.sh KERNEL INITRD [SITE]
# From the environment: MACHINE (pentium3-128mb).

set -eu
kernel=$1 initrd=$2 site=${3:-downloads.example}
lab=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
server=''
# shellcheck disable=SC2317,SC2329 # called by the trap
clean_up() {
	[ -z "$server" ] || kill "$server" 2> /dev/null || true
	rm -rf "$work"
}
trap clean_up EXIT
trap 'exit 130' INT TERM

mkdir "$work/site" "$work/probe"
echo "hello from the host" > "$work/site/hello.txt"
# Port 0: the system picks a free one, and the server says which.
python3 -I -u -m http.server 0 --bind 127.0.0.1 --directory "$work/site" > "$work/server.log" 2>&1 &
server=$!
port='' waited=0
while [ -z "$port" ] && [ "$waited" -lt 10 ]; do
	sleep 1
	waited=$((waited + 1))
	port=$(sed -n 's/.* port \([0-9]*\) .*/\1/p' "$work/server.log")
done
[ -n "$port" ] || { echo "fake-server.sh: the web server didn't start"; cat "$work/server.log"; exit 125; }

printf 'SITE=%s\nPORT=%s\n' "$site" "$port" > "$work/probe/names"
cp "$lab/probes/network/fake-server.guest.sh" "$work/probe/run.sh"
status=0
"$lab/boot/qemu.sh" -m "${MACHINE:-pentium3-128mb}" -s root -o raw \
	-n "user,restrict=on,guestfwd=tcp:10.0.2.100:80-cmd:python3 -I $lab/probes/network/relay.py $port" \
	"$kernel" "$initrd" "$work/probe" || status=$?
echo "== what the web server saw"
grep GET "$work/server.log" || true
exit "$status"
