#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: 2026 linic <linic@hotmail.ca>
#
# In the guest, as root: is Tiny Core's tce directory on the NFS share, and
# does it work from there? See nfs.sh.
#
# By now Tiny Core's start-up has mounted the share on /mnt/nfs (boot code
# nfsmount=) and made a folder of it the tce directory (tce=nfs/NAME/tce),
# loading the extension listed in its onboot.lst.

# Set by nfs.sh: vers, the NFS version it should be, and name, this boot's
# folder of the share.
# shellcheck disable=SC1091,SC2154 # nfs.sh writes it: vers= and name=
. "$LAB/names"
share=/mnt/nfs/$name
failures=0

# check NAME COMMAND...: run COMMAND, print its first line of output.
check()
{
  name=$1
  shift
  if out=$("$@" 2>&1); then
    echo "ok    $name: $(echo "$out" | head -n 1)"
  else
    echo "FAIL  $name (exit $?): $(echo "$out" | head -n 3 | tr '\n' ' ')"
    failures=$((failures + 1))
  fi
}

# shellcheck disable=SC2154
echo "== NFSv$vers on Linux $(uname -r)"
mounted=$(grep ' /mnt/nfs ' /proc/mounts)
echo "   $mounted"
type=$(echo "$mounted" | awk '{ print $3 }')
[ "$vers" = 4 ] && want=nfs4 || want=nfs

check "mounted on /mnt/nfs" test -n "$mounted"
check "type $want" test "$type" = "$want"
check "version $vers" sh -c "echo '$mounted' | grep -q 'vers=$vers'"
# Both: when the mount fails, Tiny Core still makes $share/tce the
# tce directory, as a folder in RAM.
check "the tce directory is on the share" sh -c "test -n '$mounted' && test \"\$(readlink /etc/sysconfig/tcedir)\" = '$share/tce'"
[ -n "$mounted" ] || echo "   not mounted: the two writes below land in that RAM folder"
check "read what the host wrote" cat "$share/from-host.txt"
check "write as root" sh -c "echo 'root, NFSv$vers, Linux $(uname -r)' > $share/from-guest.txt"
check "write the tce directory as tc" su tc -c "echo 'tc, NFSv$vers' > $share/tce/from-tc.txt"
check "the extension on the share was loaded at boot" test -e /usr/local/tce.installed/lab-nfs
check "it runs" lab-nfs
sync
echo "== $failures failure(s)"
exit "$failures"
