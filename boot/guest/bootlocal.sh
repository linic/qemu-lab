#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest, as /opt/bootlocal.sh: Tiny Core runs it as root at the end
# of its start-up. That's what the file is for: it's empty in core.gz.
export PATH=/usr/local/sbin:/usr/local/bin:"$PATH"
exec sh /lab/run-probe.sh
