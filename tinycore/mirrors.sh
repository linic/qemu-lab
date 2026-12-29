# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Where Tiny Core's files come from, for the scripts beside this one.
# $lab is the lab's folder. From the environment:
#   TC_MIRRORS  other mirrors, separated by spaces. A copy on this computer
#               works too: file:///srv/tinycorelinux
#   TC_HTTP     "yes": also Tiny Core's own site, after the mirrors. It has
#               no HTTPS

# mirrors: one a line, without a slash at the end.
mirrors() {
	if [ -n "${TC_MIRRORS:-}" ]; then
		# shellcheck disable=SC2020 # two kinds of space
		printf '%s\n' "$TC_MIRRORS" | tr -s ' \t' '\n\n'
	else
		# shellcheck disable=SC2154 # the caller's
		grep -v '^#' "$lab/tinycore/mirrors.txt"
	fi | sed 's|/*$||; /^$/d'
	[ "${TC_HTTP:-}" != yes ] || echo http://repo.tinycorelinux.net
}
