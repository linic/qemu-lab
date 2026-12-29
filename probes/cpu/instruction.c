/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 * SPDX-FileCopyrightText: linic <linic@hotmail.ca>
 *
 * instruction.c: execute ONE instruction and say "ok".
 *
 * Which instruction is chosen when compiling, with -DTEST_<NAME>, for
 * example:
 *
 *   gcc -m32 -DTEST_SSE2 ... -o sse2 instruction.c
 *
 * If the (real or emulated) CPU doesn't have the instruction, it raises
 * "invalid opcode". Linux turns that into SIGILL, the program dies before
 * printing anything, and the shell reports exit status 132 (128 + 4,
 * SIGILL is signal 4). So:
 *
 *   exit 0    the CPU ran the instruction
 *   exit 132  the CPU refused it (SIGILL)
 *
 * There is deliberately no C library: no printf, no startup code. A C
 * library has its own CPU-specific code (memcpy with SSE2, for example)
 * and could crash, or not, for reasons that have nothing to do with the
 * instruction under test. Here the only instructions are the ones you
 * can read in this file plus what gcc generates for -march=i386.
 *
 * The program talks to Linux directly with "int $0x80", the 32-bit
 * system call instruction: eax = system call number, then ebx, ecx, edx
 * = arguments. 4 is write(), 1 is exit().
 */

static void sys_write(const char *text, unsigned long length)
{
    long result;
    __asm__ volatile("int $0x80"
                     : "=a"(result)
                     : "a"(4), "b"(1), "c"(text), "d"(length)
                     : "memory");
}

static void sys_exit(int code)
{
    __asm__ volatile("int $0x80" : : "a"(1), "b"(code));
    for (;;) {
    }
}

static unsigned long long eight_bytes;

/* fxsave stores the FPU/MMX/SSE state in 512 bytes aligned on 16. */
static unsigned char fxsave_area[512] __attribute__((aligned(16)));

/*
 * Each test is one asm statement. The assembler accepts every x86
 * instruction whatever -march says; -march only limits what gcc itself
 * generates. That's how these programs can contain SSE while being
 * "compiled for i386".
 */
#if defined(TEST_CPUID)
/* Late 486s and later. */
#define NAME "cpuid"
#define RUN() __asm__ volatile("xor %%eax, %%eax\n\t" \
                               "cpuid" : : : "eax", "ebx", "ecx", "edx")
#elif defined(TEST_RDTSC)
/* Pentium and later: read the count of clock cycles. */
#define NAME "rdtsc"
#define RUN() __asm__ volatile("rdtsc" : : : "eax", "edx")
#elif defined(TEST_CMPXCHG8B)
/* Pentium and later: a 64-bit compare and exchange. */
#define NAME "cmpxchg8b"
#define RUN() __asm__ volatile("cmpxchg8b %0" : "+m"(eight_bytes) \
                               : : "eax", "ebx", "ecx", "edx", "cc")
#elif defined(TEST_FCOMI)
/* Pentium Pro / Pentium II and later: compare floats, set the flags. */
#define NAME "fcomi"
#define RUN() __asm__ volatile("fldz\n\tfldz\n\tfcomip\n\tfstp %%st(0)" : : : "cc")
#elif defined(TEST_LONGNOP)
/* Pentium Pro and later: a NOP of several bytes (0F 1F), which compilers
 * use to align code. */
#define NAME "longnop"
#define RUN() __asm__ volatile("nopw 0(%eax,%eax,1)")
#elif defined(TEST_FISTTP)
/* SSE3 (late Pentium 4) and later, though it uses no SSE register. */
#define NAME "fisttp"
#define RUN() __asm__ volatile("fldz\n\tfisttpl %0" : "=m"(eight_bytes))
#elif defined(TEST_CMOV)
/* Pentium Pro / Pentium II (P6) and later. */
#define NAME "cmov"
#define RUN() __asm__ volatile("xor %%eax, %%eax\n\t"     \
                               "mov $1, %%ecx\n\t"        \
                               "test %%eax, %%eax\n\t"    \
                               "cmovz %%ecx, %%eax"       \
                               : : : "eax", "ecx", "cc")
#elif defined(TEST_MMX)
/* Pentium MMX, Pentium II and later. */
#define NAME "mmx"
#define RUN() __asm__ volatile("pxor %%mm0, %%mm0\n\t" \
                               "emms" : : : "memory")
#elif defined(TEST_FXSAVE)
/* Pentium II and later (CPUID flag "fxsr"). */
#define NAME "fxsave"
#define RUN() __asm__ volatile("fxsave %0" : "=m"(fxsave_area))
#elif defined(TEST_SSE)
/* Pentium III and later. xorps works on the 128-bit xmm registers. */
#define NAME "sse"
#define RUN() __asm__ volatile("xorps %%xmm0, %%xmm0" : : : "memory")
#elif defined(TEST_SSE2)
/* Pentium 4 and later. The 0x66 prefix makes pxor work on xmm. */
#define NAME "sse2"
#define RUN() __asm__ volatile("pxor %%xmm0, %%xmm0" : : : "memory")
#elif defined(TEST_SSSE3)
/* Core 2 and later. */
#define NAME "ssse3"
#define RUN() __asm__ volatile("pshufb %%xmm0, %%xmm0" : : : "memory")
#elif defined(TEST_POPCNT)
/* Nehalem (2008) and later. */
#define NAME "popcnt"
#define RUN() __asm__ volatile("mov $5, %%eax\n\t" \
                               "popcnt %%eax, %%eax" : : : "eax", "cc")
#elif defined(TEST_ENDBR32)
/* Intel CET marker. In the "hint NOP" opcode space: a P6 or newer CPU
 * that doesn't know it runs it as a NOP. A P5 Pentium has no such
 * space and should refuse it. */
#define NAME "endbr32"
#define RUN() __asm__ volatile("endbr32")
#else
#error "Choose a test with -DTEST_NAME: build.sh has the list"
#endif

/* The linker starts the program here, since there is no C library to
 * provide main(). */
void _start(void)
{
    static const char message[] = NAME " ok\n";
    RUN();
    sys_write(message, sizeof(message) - 1);
    sys_exit(0);
}
