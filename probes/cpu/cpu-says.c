/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 * SPDX-FileCopyrightText: linic <linic@hotmail.ca>
 *
 * cpu-says.c: print what the CPU says it supports.
 *
 * The CPUID instruction (Pentium and later) returns feature bits: with
 * eax = 1 as input, edx and ecx come back with one bit per feature.
 * Programs that pick a fast code path "at runtime" ask CPUID first.
 * Linux does the same at boot and shows the result in /proc/cpuinfo.
 *
 * Comparing this output with what instruction.c actually manages to run shows
 * the difference between what a CPU *says* and what it *does*. On a real
 * CPU they match. An emulator may report a feature as missing and still
 * execute the instruction (docs/cpu-models.md).
 *
 * Same rules as instruction.c: no C library, system calls with int $0x80.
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

static unsigned long length_of(const char *text)
{
    unsigned long n = 0;
    while (text[n] != 0) {
        n++;
    }
    return n;
}

static void print(const char *text)
{
    sys_write(text, length_of(text));
}

/* One feature: its name, which register (edx or ecx) and which bit. */
struct feature {
    const char *name;
    int in_ecx;
    int bit;
};

/* The bit numbers come from Intel's manual, CPUID leaf 1. */
static const struct feature features[] = {
    {"fpu", 0, 0},     {"tsc", 0, 4},     {"cx8", 0, 8},
    {"cmov", 0, 15},   {"mmx", 0, 23},    {"fxsr", 0, 24},
    {"sse", 0, 25},    {"sse2", 0, 26},   {"sse3", 1, 0},
    {"ssse3", 1, 9},   {"sse4_1", 1, 19}, {"sse4_2", 1, 20},
    {"popcnt", 1, 23}, {"avx", 1, 28},
};

void _start(void)
{
    unsigned int eax = 1, ebx, ecx, edx;
    unsigned int i;

    __asm__ volatile("cpuid"
                     : "+a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx));

    print("CPUID says:");
    for (i = 0; i < sizeof(features) / sizeof(features[0]); i++) {
        unsigned int reg = features[i].in_ecx ? ecx : edx;
        print(" ");
        if (!((reg >> features[i].bit) & 1)) {
            print("-"); /* "-sse" means: no SSE */
        }
        print(features[i].name);
    }
    print("\n");
    sys_exit(0);
}
