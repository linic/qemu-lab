# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest: the network of boot/qemu.sh's -n, set by hand. No DHCP:
# the addresses are known, and a small system may have no client.
#
#   user    10.0.2.15; the host is 10.0.2.2, QEMU's name server 10.0.2.3
#   peer    10.0.50.N for guest N, and nothing else on the network

lab_net_up() {
	# QEMU's name for the card, then Linux's for its driver.
	case $LAB_CARD in
	e1000 | tulip) modprobe "$LAB_CARD" ;;
	pcnet) modprobe pcnet32 ;;
	ne2k_pci) modprobe ne2k-pci ;;
	rtl8139) modprobe 8139cp ;;
	virtio-net-pci) modprobe virtio_net ;;
	esac 2> /dev/null
	waited=0 card=''
	while [ -z "$card" ] && [ "$waited" -lt 10 ]; do
		for path in /sys/class/net/*; do
			# A real card has a device behind it; lo and dummy0 don't.
			[ ! -e "$path/device" ] || card=${path##*/}
		done
		[ -n "$card" ] || sleep 1
		waited=$((waited + 1))
	done
	[ -n "$card" ] || { echo "lab: no network card (no driver for $LAB_CARD in this system?)"; return 1; }
	ifconfig lo 127.0.0.1 up
	if [ "$LAB_NETWORK" = peer ]; then
		ifconfig "$card" "10.0.50.$LAB_PEER" netmask 255.255.255.0 up
	else
		ifconfig "$card" 10.0.2.15 netmask 255.255.255.0 up
		route add default gw 10.0.2.2 2> /dev/null
		echo "nameserver 10.0.2.3" > /etc/resolv.conf
	fi
	# A card needs a few seconds to find its cable, and the first program to
	# use the network too early gets "No route to host".
	waited=0
	until [ "$(cat "/sys/class/net/$card/carrier" 2> /dev/null)" = 1 ] || [ "$waited" -ge 10 ]; do
		sleep 1
		waited=$((waited + 1))
	done
	echo "lab: $card is up"
}
