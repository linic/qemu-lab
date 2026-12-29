#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# Build the processor probe into DIR: "cpu-says", which prints what CPUID
# reports; one program for each instruction below, which runs it and says
# ok; and run.sh, which runs them all.
#
# The compiler's options:
#   -m32                32-bit code
#   -march=i386         gcc itself uses only 386 instructions, so the one
#                       newer instruction is the one written in the source
#   -nostdlib -static   no C library: it has code for newer processors too
#   -ffreestanding      don't assume that there is one
#   -fno-pie -no-pie    fixed addresses, the simplest program
#   -fno-stack-protector  the protector needs the C library
#   -fcf-protection=none  no endbr32 at the start of each function, which
#                       Debian's and Ubuntu's gcc add
#   -fno-asynchronous-unwind-tables  smaller programs
#
# usage: probes/cpu/build.sh DIR      (needs gcc and binutils only)

set -eu
here=$(cd "$(dirname "$0")" && pwd)
dir=$1
instructions='cpuid rdtsc cmpxchg8b mmx cmov fcomi fxsave longnop endbr32 sse sse2 fisttp ssse3 popcnt'
flags='-m32 -march=i386 -Os -nostdlib -static -ffreestanding -fno-pie -no-pie
	-fno-stack-protector -fcf-protection=none -fno-asynchronous-unwind-tables'

mkdir -p "$dir"
# shellcheck disable=SC2086 # $flags is a list
gcc $flags -o "$dir/cpu-says" "$here/cpu-says.c"
for name in $instructions; do
	macro=TEST_$(echo "$name" | tr '[:lower:]' '[:upper:]')
	# shellcheck disable=SC2086
	gcc $flags "-D$macro" -o "$dir/$name" "$here/instruction.c"
	# An assembler or a compiler that dropped the instruction would make
	# the test pass everywhere: look for it in the program itself.
	case $name in
	mmx) wanted='%mm0' ;; sse) wanted=xorps ;; sse2) wanted='pxor.*%xmm0' ;;
	ssse3) wanted=pshufb ;; longnop) wanted=nopw ;; *) wanted=$name ;;
	esac
	objdump -d "$dir/$name" | grep -q "$wanted" || { echo "build.sh: no $wanted in $dir/$name" >&2; exit 1; }
done
echo "$instructions" > "$dir/instructions"
cp "$here/run.guest.sh" "$dir/run.sh"
