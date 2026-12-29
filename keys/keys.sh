# shellcheck shell=sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Names of keys, for the two scripts that type on the guest's keyboard:
# boot/requests.sh, when the guest asks, and film/hands.sh, from outside.
# $lab is the lab's folder.

# qemu_key NAME: NAME as QEMU's monitor takes it, keys joined by "-":
# "ctrl-c", "ret". It can also be written the way X does ("Control+c",
# "Return"): keys/keys.tsv has the names that differ. Prints why, and
# fails, for something that can't be a name. Whether QEMU has such a key,
# only QEMU says.
qemu_key() {
	case $1 in
	?*+?*) set -- "$1" "$(echo "$1" | tr '+' ' ')" ;;
	*) set -- "$1" "$(echo "$1" | tr '-' ' ')" ;;
	esac
	joined=''
	for part in $2; do
		case $part in
		Shift) part='shift' ;;
		Control | Ctrl) part=ctrl ;;
		Alt) part=alt ;;
		esac
		# shellcheck disable=SC2154 # as the header says
		known=$(awk -v name="$part" '$1 == name { print $2; exit }' "$lab/keys/keys.tsv")
		part=${known:-$part}
		case $part in
		*[!a-z0-9_]*)
			echo "'$part' (in '$1') is no QEMU key (ret, esc, a, shift-a, ctrl-alt-f2...), nor one of X's in keys/keys.tsv (Return, Escape, Control+c)"
			return 1
			;;
		esac
		joined="$joined${joined:+-}$part"
	done
	[ -n "$joined" ] || { echo "no key in '$1'"; return 1; }
	echo "$joined"
}

# text_keys TEXT: the keys that type TEXT, one a line, where a US keyboard
# has them. Prints why, and fails, if one character has no key: then it's
# better to type nothing.
text_keys() {
	printf '%s\n' "$1" | awk '
	BEGIN {
		lower = "abcdefghijklmnopqrstuvwxyz0123456789"
		upper = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
		# The characters typed without Shift, then with it, and the key of
		# each, in the same order.
		plain = " -=[]\\;'"'"'`,./\t"
		split("spc minus equal bracket_left bracket_right backslash semicolon apostrophe grave_accent comma dot slash tab", plain_key, " ")
		shifted = "!@#$%^&*()_+{}|:\"~<>?"
		split("1 2 3 4 5 6 7 8 9 0 minus equal bracket_left bracket_right backslash semicolon apostrophe grave_accent comma dot slash", shifted_key, " ")
	}
	{
		for (i = 1; i <= length($0); i++) {
			c = substr($0, i, 1)
			if (index(lower, c)) keys = keys c "\n"
			else if (index(upper, c)) keys = keys "shift-" tolower(c) "\n"
			else if (index(plain, c)) keys = keys plain_key[index(plain, c)] "\n"
			else if (index(shifted, c)) keys = keys "shift-" shifted_key[index(shifted, c)] "\n"
			else missing = missing c
		}
	}
	END {
		if (missing != "") { print "no key on a US keyboard types \"" missing "\" (ASCII only): nothing was typed"; exit 1 }
		printf "%s", keys
	}'
}
