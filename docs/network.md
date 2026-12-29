# Networks that exist only here

None of these needs root, and none changes the host's own network.

## Out through the host

`-n user` puts the guest behind QEMU's NAT, like a computer behind a home
router. It can call out, and nobody can call in.

| Address | What |
|---|---|
| 10.0.2.15 | the guest |
| 10.0.2.2 | the host, including servers that only listen on 127.0.0.1 |
| 10.0.2.3 | QEMU's name server |

The lab sets these addresses itself. With `-n dhcp`, Tiny Core asks for
them during its start-up, as it does on most networks, and the lab stays out
of it.

A proxy that the host uses for HTTPS also applies to the guest, and the
guest may not trust its certificate authority. Certificate errors in the
guest then say nothing about the real site.

## A closed world with fake servers

`probes/network/fake-server.sh` is for testing what downloads things: an
installer, an updater. `restrict=on` closes every way out, and `guestfwd`
opens one address that leads to a server of the test's. With a line in
/etc/hosts, the guest reaches it by the real site's name.

The test then gives the same result every day, and the server can misbehave
on purpose: a wrong checksum, half a file, an old version.

For HTTPS, the server needs a certificate that the guest trusts. The test
makes a certificate authority of its own and adds it to the guest.
A test of tcz-pointer-mirror does this for several sites at once:
docs/elsewhere.md says where.

## Several guests

`boot/peers.sh` boots any number of guests on one emulated Ethernet. Guest N
is 10.0.50.N. `probes/network/guests.sh` checks that each hears all the
others, and is the place to start for a server and its clients.

There is nothing else on that network: no DHCP, no name server, no internet.

The guests don't boot at the same speed, so a test can't count on time. It
has meeting points instead. This is one script, which every guest runs:

    . /mnt/sda/tcz-peers.sh
    server=$(tcz_peer_ipv4 1)               # 10.0.50.1
    if [ "$TCZ_PEER" = 1 ]; then
        foo --listen 7000 > /tmp/foo.log 2>&1 &
    fi
    tcz_peers_wait listening                # every guest gets here first
    [ "$TCZ_PEER" = 1 ] || foo --connect "$server" 7000
    tcz_peers_wait done                     # and nobody leaves too early

`tcz_peers_wait NAME` returns when every guest has called it with that name.
It fails if one of them has stopped before. That guest's failure is then the
one to read.

For extensions, that is `make qemu-test-peers PEERS_TEST_SCRIPT=test/peers.sh`,
or by hand:

    extensions/probe.sh -t test/peers.sh out/probe foo.tcz
    boot/peers.sh 3 out/peers -m 486 KERNEL INITRD out/probe

- **IPv6** comes with `ipv6-netfilter-KERNEL` among the extensions that the
  test needs. Guest N is then also fd50::N (`tcz_peer_ipv6 N`).
- **Before the script runs**, each guest has already reached each other one
  at each address. A network that doesn't work fails there, not in your test.
- **An answer comes from the address of the same family:** a guest that sent
  to fd50::1 is heard from fd50::2, not from 10.0.50.2.
- **Each guest is a whole QEMU**, with its own RAM and its own share of the
  processor.

## Extensions on an NFS share

A computer without a disk can have its extensions on a server. Tiny Core has
two boot codes for it: `nfsmount=SERVER:FOLDER` and `tce=nfs/...`.
`probes/nfs/nfs.sh` boots with them, loads an extension from the share, and
writes there as root and as tc. Then it checks from this computer that the
files arrived:

    probes/nfs/nfs.sh cache/tinycore/vmlinuz cache/tinycore/core.gz /srv/tinycore-nfs

It needs an NFS server on this computer. The one that needs no kernel
support is NFS-Ganesha, and it's the one that this was tried with:

    sudo apt-get install nfs-ganesha nfs-ganesha-vfs rpcbind squashfs-tools
    sudo mkdir -p /srv/tinycore-nfs && sudo chown "$USER" /srv/tinycore-nfs
    sudo ganesha.nfsd -F -f probes/nfs/ganesha.conf &

The kernel's own server should do as well. This is untested:

    sudo apt-get install nfs-kernel-server
    echo '/srv/tinycore-nfs 127.0.0.1(rw,insecure,no_subtree_check)' | sudo tee -a /etc/exports
    sudo exportfs -ra

`127.0.0.1` because QEMU's NAT connects from there, and `insecure` because
it does so from a port above 1024.

What it found on Tiny Core 17.1:

- **Version 3 works, version 4 doesn't.** The mount command in core.gz is
  BusyBox's, and says "NFSv4 not supported". `NFS_VERSIONS="3 4"` tries both
  on a system that has another one.
- **An option breaks version 3.** `nfsmount=SERVER:FOLDER:vers=3` makes the
  start-up script drop `nolock`, and the mount fails. `NFS_VERSIONS=3o`
  shows it.
- **A mount that fails looks like one that works.** Tiny Core then makes the
  folder in RAM. Extensions and backups go there and are gone after a
  reboot. That's why the probe also looks from this side.

## Which card

`NET_CARD` sets it, and the machine file gives a default. These worked with
Tiny Core 17.1's kernel: `e1000`, `tulip`, `pcnet`, `virtio-net-pci`.
`tulip` is a DEC 21143, common in the years of the Pentium. A system without
the driver says "no network card".

For Wi-Fi without a card: docs/wifi.md.
