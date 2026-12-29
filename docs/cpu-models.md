# What QEMU's processors really refuse

A test on an emulated Pentium is worth something only if QEMU refuses
what a Pentium lacks. It refuses some of it. `probes/cpu/cpu.sh` runs one
tiny program per instruction and prints what happened.

## Results

QEMU 8.2.2, the same in user mode and in a whole emulated PC:

| | 486 | pentium | pentium2 | pentium3 | A real processor has it from |
|---|---|---|---|---|---|
| cpuid | runs | runs | runs | runs | the late 486s |
| rdtsc | **runs** | runs | runs | runs | the Pentium |
| cmpxchg8b | refused | runs | runs | runs | the Pentium |
| MMX | **runs** | runs | runs | runs | the Pentium MMX |
| cmov | refused | refused | runs | runs | the Pentium Pro |
| fcomi | refused | refused | runs | runs | the Pentium Pro |
| fxsave | refused | refused | runs | runs | the Pentium II |
| long NOP | **runs** | **runs** | runs | runs | the Pentium Pro |
| endbr32 | **runs** | **runs** | runs | runs | the Pentium Pro, where it does nothing |
| SSE | refused | refused | refused | runs | the Pentium III |
| SSE2 | refused | refused | refused | **runs** | the Pentium 4 |
| fisttp (SSE3) | **runs** | **runs** | **runs** | **runs** | the late Pentium 4s |
| SSSE3 | refused | refused | refused | refused | the Core 2 |
| popcnt | refused | refused | refused | refused | the first Core i7s |

Bold marks where QEMU runs what the real processor would refuse. The
last column comes from what is generally known of these processors, not
from a test on them.

## What to make of it

- **QEMU is trustworthy for cmov and SSE.** Those are what a compiler set
  for a newer processor uses most, so a wrong setting usually shows.
- **It can't show the bold ones.** The long NOP and `endbr32` matter most
  on a Pentium, because compilers add them on their own. Only reading the
  program's instructions finds them. A first look, with binutils:
  `objdump -d PROGRAM | grep -E 'nop[wl]|endbr32|fisttp'`.
- **A 486 is worse off:** rdtsc and MMX run there too. For MMX, look for
  `%mm[0-7]` in the same listing.
- **Taking a feature away only changes what the processor says.** With
  `-cpu pentium,-mmx`, CPUID no longer reports MMX, and MMX still runs.
- **QEMU's `pentium` is a Pentium MMX.** The first Pentiums had no MMX.

A test run and a scan each see what the other can't. The scan reads code
that the run never reached, and can't tell whether a program checks the
processor before it uses an instruction. The run shows that check working.

## Three traps in writing such a test

- **The compiler may remove the instruction.** A C program with SSE2
  intrinsics once printed "ok" on `pentium2`: gcc had turned them into
  plain integer code. So the probe uses assembly, and `build.sh` looks for
  each instruction in the finished program.
- **The C library has code for newer processors.** The probe uses none.
- **Ubuntu's and Debian's gcc add `endbr32` everywhere.** The probe turns
  that off, or every program would test it.

## Without KVM, always

With KVM (`-accel kvm`) the host's own processor runs the guest's
instructions, and it has SSE whatever `-cpu` says. The lab always passes
`-accel tcg`.
