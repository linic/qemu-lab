# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# In the guest: it booted and runs programs. What is left?
grep -E '^(MemTotal|MemAvailable):' /proc/meminfo
