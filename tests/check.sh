# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# For the tests: run a command, compare its exit status and look for a
# text in its output. ". tests/check.sh", then check..., then results.
failures=0
log=$(mktemp)
trap 'rm -f "$log"' EXIT

# check WANTED_STATUS WANTED_TEXT WHAT COMMAND...
check() {
	wanted=$1 text=$2 what=$3
	shift 3
	status=0
	"$@" > "$log" 2>&1 || status=$?
	if [ "$status" = "$wanted" ] && grep -q -e "$text" "$log"; then
		echo "ok    $what"
	else
		echo "FAIL  $what: status $status (wanted $wanted), looking for \"$text\" in:"
		sed 's/^/      /' "$log"
		failures=$((failures + 1))
	fi
}
results() {
	if [ "$failures" != 0 ]; then echo "$failures failed"; exit 1; fi
}
