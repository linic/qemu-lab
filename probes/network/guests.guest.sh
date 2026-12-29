# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In each guest: find every other one. See guests.sh.
other=1 failed=0
while [ "$other" -le "$LAB_PEERS" ]; do
	if [ "$other" != "$LAB_PEER" ]; then
		# They don't boot at the same speed: keep trying for a while.
		tries=0
		until ping -c 1 -W 1 "10.0.50.$other" > /dev/null 2>&1 || [ "$tries" -ge 60 ]; do
			sleep 1
			tries=$((tries + 1))
		done
		if [ "$tries" -lt 60 ]; then
			echo "guest $LAB_PEER hears guest $other"
		else
			echo "guest $LAB_PEER never heard guest $other"
			failed=1
		fi
	fi
	other=$((other + 1))
done
# Stay to answer the guests that are still trying.
sleep 15
exit "$failed"
