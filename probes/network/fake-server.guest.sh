# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest: fetch a page from the fake site, then try the ways out that
# should be closed. See fake-server.sh.
# shellcheck disable=SC1091 # made by fake-server.sh
. "$LAB/names"
echo "10.0.2.100 $SITE" >> /etc/hosts
failed=0
answer=$(wget -q -O - "http://$SITE/hello.txt")
echo "$SITE says: ${answer:-nothing}"
[ "$answer" = "hello from the host" ] || failed=1

# With restrict=on, even the host's own address is out of reach.
if wget -q -T 5 -O - "http://10.0.2.2:$PORT/hello.txt" > /dev/null 2>&1; then
	echo "10.0.2.2 answers: the guest isn't closed in"
	failed=1
else
	echo "10.0.2.2 doesn't answer: the guest is closed in"
fi
exit "$failed"
