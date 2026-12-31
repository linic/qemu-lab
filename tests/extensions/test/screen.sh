#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest, with TEST_SCREEN=yes: is this text on the screen? /dev/vcs1
# is what tty1 shows, one byte for each letter.

echo "a line for the screen"
sleep 3
shown=$(sudo cat /dev/vcs1)
echo "$shown" | grep -q "a line for the screen" || { echo "FAILED: the screen doesn't have it:"; echo "$shown" | fold -w 80; exit 1; }
echo "the screen has it"
