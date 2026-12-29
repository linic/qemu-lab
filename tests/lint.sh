#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Read every script without running it: shellcheck for the shell, a
# compile for Python, a licence line everywhere, and no path in the docs
# that leads nowhere.

set -u
cd "$(dirname "$0")/.." || exit 1
failed=0
files=$(git ls-files)

shell=$(echo "$files" | while read -r f; do
	if head -n 2 "$f" | grep -qE '^#!/bin/sh|shellcheck shell=sh'; then echo "$f"; fi
done)
# shellcheck disable=SC2086 # a list of files, no spaces in them
shellcheck -x $shell || failed=1

for f in $(echo "$files" | grep '\.py$'); do
	python3 -I -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$f" || failed=1
done

# The licence is in the file's first lines, or REUSE.toml gives it.
for f in $(echo "$files" | grep -vE '\.(md|patch)$|^LICENSES/|^REUSE.toml$|^\.gitignore$'); do
	head -n 8 "$f" | grep -q SPDX-License-Identifier || { echo "no licence line: $f"; failed=1; }
done

# Paths of this repository that the guide names. Another repository's file
# is only in docs/elsewhere.md, which is left out. "foo" is anybody's.
for doc in $(echo "$files" | grep '\.md$' | grep -v elsewhere.md); do
	# shellcheck disable=SC2013 # no spaces in them
	for path in $(grep -oP '(?<![\w/.-])(boot|docs|extensions|film|hardware|keys|machines|probes|tests|tinycore|tools)/[A-Za-z0-9_./-]*[A-Za-z0-9_]' "$doc" | grep -v foo | sort -u); do
		[ -e "$path" ] || [ -e "$(dirname "$doc")/$path" ] || { echo "$doc names $path, which isn't here"; failed=1; }
	done
done

[ "$failed" = 0 ] && echo "lint: $(echo "$files" | wc -l) files, nothing to say"
exit "$failed"
