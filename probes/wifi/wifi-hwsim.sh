#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# A Wi-Fi lab with no Wi-Fi card: boot a product in QEMU, make two
# software radios with mac80211_hwsim (wlan0 and wlan1, which hear each
# other), run hostapd on wlan0 as a WPA2 access point and wpa_supplicant
# on wlan1 as its client, both with -dd (their most detailed log), and
# print what matters in each log. This is how the failures in
# docs/wifi.md were found.
#
# What the radios need from the kernel: cfg80211, mac80211 (with a
# rate-control algorithm built in, CONFIG_MAC80211_RC_MINSTREL),
# mac80211_hwsim, and the crypto modules a WPA2 key asks for (ccm, ctr,
# for CCMP). They come from the module extensions in TCZ_DIR whose
# names start with WIRELESS (default: wireless-), and every one that
# EXTRA_MODULES names (for instance other-modules, to see whether a
# missing module is the cause).
#
# usage: probes/wifi/wifi-hwsim.sh KERNEL INITRD TCZ_DIR [EXTENSION ...]
#   TCZ_DIR      the extensions: the wireless module extension,
#                hostapd.tcz, and the client's (default:
#                wpa_supplicant-dbus.tcz), with their dependencies
#   EXTENSION    other extensions to load first, by name
# The environment can set:
#   CLIENT       the client's extension (default wpa_supplicant-dbus)
#   PASSPHRASE   the client's passphrase (default: the access point's;
#                set another to watch a wrong one fail)
#   MACHINE      one of machines/ (default pentium-32mb)
#   EXTRA_MODULES  more module extensions to load, by name

set -eu
kernel=$1 initrd=$2 tcz=$3
shift 3
lab=$(cd "$(dirname "$0")/../.." && pwd)
client=${CLIENT:-wpa_supplicant-dbus}
disk=$(mktemp -d)
trap 'rm -rf "$disk"' EXIT

modules=''
for f in "$tcz"/"${WIRELESS:-wireless-}"*.tcz; do modules="$modules $(basename "$f")"; done
# shellcheck disable=SC2086 # one argument for each name
"$lab/tinycore/extensions.sh" -b -k "$kernel" -l "$tcz" "$disk/ext" $modules ${EXTRA_MODULES:-} hostapd "$client" "$@"
printf '%s\n' "$client" "$@" > "$disk/load"
printf '%s\n' "${PASSPHRASE:-correct horse battery}" > "$disk/passphrase"
cp "$lab/probes/wifi/wifi-hwsim.guest.sh" "$disk/run.sh"
"$lab/boot/qemu.sh" -m "${MACHINE:-pentium-32mb}" "$kernel" "$initrd" "$disk"
