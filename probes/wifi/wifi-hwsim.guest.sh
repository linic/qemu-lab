# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
# In the guest: the access point, the client, and the lines of their logs
# that tell the story. See wifi-hwsim.sh. Each grep below is there because
# a failure of docs/wifi.md showed up in that line.
d=$LAB/ext
avail() { awk '/^MemAvailable/ { print $2 " kB" }' /proc/meminfo; }
echo "== MemAvailable at boot: $(avail)"
for f in "$d"/wireless-*.tcz "$d"/*-modules-*.tcz; do
	[ ! -f "$f" ] || tce-load -i "$f" > /dev/null
done
tce-load -i "$d/hostapd.tcz" > /dev/null
# shellcheck disable=SC2013 # one name a line
for e in $(cat "$LAB/load"); do tce-load -i "$d/$e.tcz" > /dev/null; done

echo "== modprobe mac80211_hwsim radios=2, and what the kernel said"
sudo modprobe mac80211_hwsim radios=2 || echo "modprobe failed"
sleep 3
# "Failed to select rate control algorithm" here: no minstrel.
dmesg | grep -iE 'hwsim|phy[0-9]|rate control|cfg80211|regulatory' | tail -n 12
ls /sys/class/net

echo "== hostapd -dd on wlan0 (WPA2, CCMP)"
cat > /tmp/hostapd.conf <<'CONF'
interface=wlan0
driver=nl80211
ssid=lab-test
hw_mode=g
channel=6
wpa=2
wpa_key_mgmt=WPA-PSK
rsn_pairwise=CCMP
wpa_passphrase=correct horse battery
CONF
sudo sh -c 'hostapd -dd /tmp/hostapd.conf > /tmp/hostapd.log 2>&1 &'
sleep 8
# FATAL_FAILURE in the group state machine: the kernel couldn't take
# the group key (a crypto module is missing). "Interface
# initialization failed" follows it.
grep -E 'FATAL_FAILURE|Interface initialization failed|AP-ENABLED|AP-DISABLED|Could not' /tmp/hostapd.log | head -n 10

echo "== wpa_passphrase from a file (as wifi.sh calls it)"
wpa_passphrase lab-test < "$LAB/passphrase" > /tmp/w.conf
echo "wpa_passphrase exit status: $?"
grep -v 'psk=' /tmp/w.conf
sudo sh -c 'echo ctrl_interface=/var/run/wpa_supplicant >> /tmp/w.conf'

echo "== wpa_supplicant -dd on wlan1, for 90 s"
sudo ifconfig wlan1 up
# shellcheck disable=SC2024 # the log is the tc user's
sudo timeout 90 wpa_supplicant -dd -i wlan1 -D nl80211 -c /tmp/w.conf > /tmp/wpa.log 2>&1 &
n=0
until sudo wpa_cli -i wlan1 status 2> /dev/null | grep -q wpa_state=COMPLETED || [ $n -ge 85 ]; do sleep 1; n=$((n + 1)); done
pid=$(pidof wpa_supplicant)
[ -z "$pid" ] || echo "wpa_supplicant VmRSS: $(awk '/^VmRSS/ { print $2 " kB" }' "/proc/$pid/status")"
echo "MemAvailable: $(avail)"
# shellcheck disable=SC2024 # the file is the tc user's
sudo wpa_cli -i wlan1 status > /tmp/status 2> /dev/null
grep -E '^(wpa_state|key_mgmt|pairwise_cipher|ssid)=' /tmp/status
echo "-- the client's states, and why it left"
grep -E 'State: |CTRL-EVENT-(CONNECTED|DISCONNECTED|SSID-TEMP-DISABLED)|4-Way Handshake failed' /tmp/wpa.log | head -n 30
echo "-- the access point's view of the handshake"
# "Reject 4-way handshake to collect more entropy": hostapd's random
# pool isn't ready yet, and the client takes it for a wrong passphrase.
grep -E 'entropy|4-Way Handshake|AP-STA-CONNECTED|AP-STA-DISCONNECTED|EAPOL-4WAY-HS-COMPLETED|MIC' /tmp/hostapd.log | grep -v hexdump | head -n 20
sudo wpa_cli -i wlan1 terminate > /dev/null 2>&1
sudo pkill hostapd
# The probe's verdict: did the client connect?
grep -q wpa_state=COMPLETED /tmp/status
