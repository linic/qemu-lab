# WPA2 with no Wi-Fi card

This needs a kernel with mac80211_hwsim, among the modules or built in.
Tiny Core 17.1's own `wireless` extension doesn't have it, so the probe stops
there at `modprobe`. It is for a kernel that you compile. The one that taught
what follows was a 4.19, in a system for 32 MB of RAM.

## The lab

`mac80211_hwsim radios=2` makes two software radios, wlan0 and wlan1,
that hear each other through the kernel. Everything between them is
the real code path: scans, association, the WPA2 4-way handshake, the
keys going into the kernel's crypto, and encrypted frames. So one
machine can be a WPA2 access point and its own client:

- wlan0: hostapd (WPA2, CCMP, a passphrase), and busybox's udhcpd to
  hand out an address.
- wlan1: the client, either wpa_supplicant by itself or Tiny Core's
  wifi.sh, which scans with iwlist, writes the configuration with
  wpa_passphrase, starts wpa_supplicant and asks for an address with
  udhcpc.

An address on wlan1 means the whole chain works: the DHCP exchange
goes over the simulated air, encrypted with the keys the handshake
made. `probes/wifi/wifi-hwsim.sh` runs the access point and wpa_supplicant
with their full logs and prints the lines below.

## What stopped it, in the order it was found

### 1. No rate control

Symptom: `modprobe mac80211_hwsim` fails, "unknown symbol in module,
or unknown parameter".

Found in dmesg:

    ieee80211 phy0: Failed to select rate control algorithm
    ieee80211 phy0: Failed to initialize rate control algorithm

Cause: mac80211 needs a rate-control algorithm built in (minstrel) to
register a radio that doesn't do rate control in its own hardware.
With CONFIG_MAC80211_RC_MINSTREL off it registers none: not hwsim's,
and not ath5k's either. modprobe's message is generic; dmesg has the
reason.

Fix: CONFIG_MAC80211_RC_MINSTREL=y, CONFIG_MAC80211_RC_MINSTREL_HT=y,
and minstrel_ht as the default.

### 2. No wireless extensions

This one was found in the kernel's configuration before it could show
(CONFIG_CFG80211_WEXT is off in tcl-core-560z's configurations), while
reading what wifi.sh calls: iwconfig and iwlist.

Cause: they speak the old wireless-extensions interface, which
cfg80211 answers only with CONFIG_CFG80211_WEXT. Tiny Core's wifi.sh
finds the card with iwconfig and scans with iwlist.

Fix: CONFIG_CFG80211_WEXT=y.

### 3. The WPA2 crypto modules in another extension

Symptom: hostapd stops at once:

    WPA: group state machine entering state FATAL_FAILURE
    Interface initialization failed

Cause: at start hostapd sets the group key, and the kernel builds
ccm(aes) for CCMP: modules ccm and ctr. They were in other-modules,
not in the wireless extension, so they weren't there to load.
`EXTRA_MODULES=other-modules-KERNEL probes/wifi/wifi-hwsim.sh ...` proves
it: with that extension loaded too, hostapd starts.

Fix: the wireless extension carries ccm, ctr, gcm, ghash-generic,
cmac and seqiv.

### 4. wpa_passphrase and a passphrase from a file

Symptom: wifi.sh says "Attempting auto connection" and never connects.

Found by running what wifi.sh runs, `wpa_passphrase SSID < FILE`:

    # reading passphrase from stdin
    tcgetattr: Inappropriate ioctl for device

Cause: wpa_passphrase 2.11 turns the terminal's echo off before it
reads, and stops (writing nothing, exit status 1) when stdin isn't a
terminal.

Fix, in wpa_passphrase: turn echo off only when stdin is a terminal.

### 5. hostapd short of entropy

Symptom: the client associates, then

    WPA: 4-Way Handshake failed - pre-shared key may be incorrect
    CTRL-EVENT-SSID-TEMP-DISABLED ... duration=10 reason=WRONG_KEY

with the right passphrase (wpa_passphrase's psk matched one computed
on the host: PBKDF2-HMAC-SHA1, the SSID as salt, 4,096 rounds).

Found on the access point's side of the log:

    WPA: Not enough entropy in random pool to proceed - reject first 4-way handshake
    WPA: Reject 4-way handshake to collect more entropy for random number generation

Cause: a fresh QEMU guest has collected little entropy, and hostapd
refuses the first two handshakes until its own pool is ready. The
client can't tell a refusal from a wrong passphrase, so it waits 10 s,
then 26 s, before it tries again, longer than wifi.sh waits. A real
access point has been running long enough not to do this.

Fix, in the lab only: connect once with wpa_supplicant and wait for
it (about 50 s), then start the test proper.

### 6. ps

Symptom: wifi.sh prints "ps: not found".

Cause: wifi.sh stops the wpa_supplicant and udhcpc it started by
finding them with ps, and that system's busybox was built without it.

Fix: ps in busybox.

## What it costs, at 32 MB

Measured once connected:

- A wpa_supplicant built without OpenSSL and D-Bus: 2.4 MB resident;
  MemAvailable 10.3 MB.
- Tiny Core's (wpa_supplicant-dbus with OpenSSL, D-Bus, readline):
  5.8 MB resident; MemAvailable 9.2 MB.
