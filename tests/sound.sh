#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# The sound probes, with Tiny Core's own kernel and extensions. The second
# needs pulseaudio and pulseaudio-utils.

set -u
cd "$(dirname "$0")/.." || exit 1
. tests/check.sh
tinycore/download.sh cache/tinycore || exit 1
kernel=cache/tinycore/vmlinuz initrd=cache/tinycore/core.gz
check 0 "right .* 880 Hz" "an AC97 plays both rates" probes/sound/card.sh ac97 $kernel $initrd
check 0 "right .* 880 Hz" "one guest hears the other" probes/sound/pair.sh $kernel $initrd
results
