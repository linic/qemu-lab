# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>

# Make targets for a repository that makes a Tiny Core of its own: a
# core.gz, a kernel, or both. Boot it on an emulated PC and check that
# everything in it works. docs/in-a-repository.md is the guide.
#
# The lab is a git submodule of that repository, which includes this file
# from its Makefile, after saying where its system is:
#
#   QEMU_SYSTEM = build/boot   # the folder with vmlinuz and core.gz
#   QEMU_NEEDS  = build/boot   # what has to be made first
#   include qemu-lab/core.mk
#
#   make boot        boot it, start each program that Tiny Core 17.1's
#                    core.gz is made of, and run your own checks
#   make boot-nfs    boot it with its tce directory on an NFS share of this
#                    computer (NFS_DIR)
#   make boot-shell  a shell in it
#
# Every setting below can be given before the include or on make's command
# line: make boot QEMU_CPU=pentium2.

QEMU_LAB := $(patsubst %/,%,$(dir $(lastword $(MAKEFILE_LIST))))

ifeq ($(strip $(QEMU_SYSTEM)),)
$(error set QEMU_SYSTEM, the folder with your vmlinuz and core.gz, before including $(QEMU_LAB)/core.mk)
endif
QEMU_NEEDS ?=

# Your own checks: check "NAME" COMMAND..., one a line
# (probes/core/core.sh). They're run as the user tc.
CHECKS     ?= $(wildcard test/checks.sh)
# Files that they use, which they find in $LAB.
BOOT_FILES ?=
# Lines that the boot has to print, for what the kernel or Tiny Core only
# says before any program can look.
BOOT_LOG   ?= $(wildcard test/boot-log.txt)
# The checks of the lab that your system can't pass, because it leaves that
# program out. Separated by commas.
SMOKE_SKIP ?=

# A file of machines/. The others change one of its settings: the processor
# (QEMU's name: 486, pentium, pentium2...), the RAM in MB.
QEMU_MACHINE ?= 486
QEMU_CPU     ?=
QEMU_RAM     ?= 256
# Seconds. It measures this computer, not the guest: be generous.
QEMU_TIMEOUT ?= 600

# The folder that an NFS server on this computer shares, writable by you
# (docs/network.md says how to set one up), and how the guest finds it.
NFS_DIR      ?=
NFS_SERVER   ?= 10.0.2.2
NFS_EXPORT   ?= $(NFS_DIR)
# Add 4 if your mount knows NFSv4: the BusyBox of the official 17.1 doesn't.
NFS_VERSIONS ?= 3
# A folder whose files replace core.gz's for this test.
NFS_OVERLAY  ?=

# Where the results go: output.txt, serial.log, artifacts/.
QEMU_RESULTS ?= build/qemu-boot

qemu_computer = MACHINE=$(QEMU_MACHINE) $(if $(QEMU_CPU),CPU=$(QEMU_CPU)) RAM=$(QEMU_RAM) TIMEOUT=$(QEMU_TIMEOUT)
qemu_system   = $(QEMU_SYSTEM)/vmlinuz $(QEMU_SYSTEM)/core.gz

.PHONY: boot boot-nfs boot-shell
boot: $(QEMU_NEEDS) ## Boot the system in QEMU and check each of its programs
	$(qemu_computer) $(QEMU_LAB)/probes/core/core.sh -d $(QEMU_RESULTS) $(if $(strip $(CHECKS)),-c $(CHECKS)) \
	  $(foreach file,$(BOOT_FILES),-f $(file)) $(if $(strip $(SMOKE_SKIP)),-s '$(SMOKE_SKIP)') \
	  $(if $(strip $(BOOT_LOG)),-l $(BOOT_LOG)) $(qemu_system)

boot-nfs: $(QEMU_NEEDS) ## Boot the system with its tce directory on NFS_DIR, an NFS share of this computer
	@[ -n "$(NFS_DIR)" ] || { echo "set NFS_DIR, the folder that your NFS server shares: $(QEMU_LAB)/docs/network.md" >&2; exit 1; }
	$(qemu_computer) NFS_VERSIONS='$(NFS_VERSIONS)' OVERLAY='$(NFS_OVERLAY)' \
	  $(QEMU_LAB)/probes/nfs/nfs.sh $(qemu_system) $(NFS_DIR) $(NFS_SERVER):$(NFS_EXPORT)

boot-shell: $(QEMU_NEEDS) ## A shell in the system
	$(if $(QEMU_CPU),CPU=$(QEMU_CPU)) RAM=$(QEMU_RAM) $(QEMU_LAB)/boot/qemu.sh -m $(QEMU_MACHINE) -i $(qemu_system)

# Plain "make" takes the first target it reads. That one is yours to
# choose, even if it comes after this file.
ifeq ($(.DEFAULT_GOAL),boot)
.DEFAULT_GOAL :=
endif
