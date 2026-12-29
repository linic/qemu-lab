#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Download a file once, and only accept the one with this sha256. The
# checksum is written in the lab, so a test means the same thing next
# year: a changed file stops here instead of changing a result.
#
# usage: tools/fetch.sh FILE SHA256 URL [URL ...]   (tried in order)

set -eu
file=$1 sha256=$2
shift 2
good() { echo "$sha256  $1" | sha256sum -c --quiet > /dev/null 2>&1; }
if [ -f "$file" ] && good "$file"; then exit 0; fi
mkdir -p "$(dirname "$file")"
for url in "$@"; do
	echo "fetch.sh: $url"
	if curl -fsSL --connect-timeout 15 -o "$file.part" "$url" && good "$file.part"; then
		mv "$file.part" "$file"
		exit 0
	fi
	echo "fetch.sh: not there, or not the file with sha256 $sha256"
done
rm -f "$file.part"
exit 1
