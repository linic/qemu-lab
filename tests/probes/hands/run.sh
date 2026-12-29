# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest (Tiny Core): a terminal on Xvesa, that tests/hands.sh types
# into from the host. The answer is what arrived.
tce-load -i "$LAB/ext/Xvesa.tcz" "$LAB/ext/aterm.tcz" > /tmp/load.log 2>&1 || { cat /tmp/load.log; exit 1; }
sudo chmod 666 /dev/console
Xvesa :0 -br -screen 640x480x16 -nolisten tcp > /tmp/x.log 2>&1 &
waited=0
until [ -S /tmp/.X11-unix/X0 ]; do
	[ "$waited" -lt 30 ] || { echo "no X server after 30 s"; cat /tmp/x.log; exit 1; }
	sleep 1
	waited=$((waited + 1))
done
cd /tmp || exit 1
DISPLAY=:0 aterm -geometry 80x24+0+0 > /dev/null 2>&1 &
sleep 2
echo "== ready" > /dev/console

waited=0
until [ -e /tmp/over ] || [ "$waited" -ge 40 ]; do
	sleep 1
	waited=$((waited + 1))
done
for typed in slow fast hidden; do
	echo "$typed: $(cat "/tmp/$typed" 2> /dev/null)"
done
