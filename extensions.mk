# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>

# Make targets for a repository that makes Tiny Core extensions: load them
# and test them in Tiny Core, on an emulated PC, and film it.
# docs/in-a-repository.md is the guide.
#
# The lab is a git submodule of that repository, which includes this file
# from its Makefile, after saying where its extensions are:
#
#   QEMU_EXTENSIONS_DIR = build/out          # the folder with the .tcz files
#   QEMU_EXTENSIONS     = foo foo-doc        # their names
#   QEMU_NEEDS          = build/out/foo.tcz  # what has to be made first
#   include qemu-lab/extensions.mk
#
# That folder is all that the lab wants to know. However it was filled, each
# NAME.tcz has its NAME.tcz.dep beside it if it depends on something, and
# may have its NAME.tcz.md5.txt, which is then checked.
#
#   make qemu-test        boot Tiny Core, load the extensions, run
#                         test/run.sh
#   make qemu-test-alone  one more boot for each of TEST_ALONE, with only
#                         what that extension's .dep brings
#   make qemu-test-peers  QEMU_PEERS guests on one network, each running
#                         PEERS_TEST_SCRIPT
#   make test             these three, as far as they're set
#   make qemu-boot BOOT=NAME  one more boot like qemu-test-alone's, with
#                         other settings; nothing else is made or booted
#   make qemu-video       film qemu-test, with its sound
#   make qemu-video-peers film qemu-test-peers, the screens side by side,
#                         with their sound if they have a card
#   make qemu-shell       a shell in Tiny Core, with the same disk
#
# Every setting below can be given before the include or on make's command
# line: make qemu-test QEMU_CPU=pentium2.

QEMU_LAB := $(patsubst %/,%,$(dir $(lastword $(MAKEFILE_LIST))))

# ---------------------------------------------------------------
# The extensions

ifeq ($(strip $(QEMU_EXTENSIONS_DIR)),)
$(error set QEMU_EXTENSIONS_DIR, the folder with your .tcz files, before including $(QEMU_LAB)/extensions.mk)
endif
# The names can come from the folder itself, when the build decides what is
# in it. Then only a target that boots needs them, once QEMU_NEEDS is made:
#
#   QEMU_EXTENSIONS = $(basename $(notdir $(shell ls build/out/*.tcz 2>/dev/null)))
#
# With "=", not ":=", which looks once, before anything is made. And not with
# $(wildcard), which remembers what it saw the first time.
QEMU_EXTENSIONS ?=
QEMU_NEEDS ?=
# Folders with more extensions that yours or their test depend on, and that
# Tiny Core doesn't have. Searched before Tiny Core's mirrors.
QEMU_LOCAL_DIRS ?=
# Variables for the test: TCZ_VERSION=1.2.
QEMU_VARIABLES ?=

# ---------------------------------------------------------------
# The test

# The script that runs in the guest once the extensions are loaded. All of
# its folder goes with it.
TEST_SCRIPT ?= test/run.sh
# More files for it, such as a program that the build makes for the test.
# They're put beside the script. Each needs a rule that makes it.
TEST_FILES  ?=
# Extensions that only the test needs, without .tcz: an X server, say.
# "-KERNEL" at the end of a name stands for the kernel's release.
TEST_DEPS   ?=
# no: load nothing. The script does it, where one can see it.
TEST_LOAD   ?= yes
# yes: show what the test prints on the guest's screen too, for a film. Not
# for a test that types on the console, or draws on it: they'd mix.
TEST_SCREEN ?= no
# yes: put xkeys beside the script, which types and clicks in a window of X.
# The lab compiles it, once, in Tiny Core (keys/build.sh).
TEST_XKEYS  ?= no
# The extensions to test alone too. The main test loads all of them, so one
# whose .dep forgets another still passes there.
TEST_ALONE  ?=
# The script for several guests. Set here, it's part of "make test".
PEERS_TEST_SCRIPT ?=
QEMU_PEERS  ?= 2
# For make qemu-boot: the extensions to boot, and where the results go.
BOOT        ?=
BOOT_DIR    ?= $(QEMU_BUILD_DIR)/qemu-boot

# ---------------------------------------------------------------
# The computer

# A file of machines/. The others change one of its settings: the processor
# (QEMU's name: 486, pentium, pentium2...), the RAM in MB.
QEMU_MACHINE   ?= 486
QEMU_CPU       ?=
QEMU_RAM       ?=
# Seconds. It measures this computer, not the guest: be generous.
QEMU_TIMEOUT   ?= 900
# none, or user: the internet, through this computer.
QEMU_NETWORK   ?= none
# More boot codes (vga=788: an 800x600 framebuffer), more options for QEMU.
# For guest 2 alone, of several: export GUEST_OPTIONS_2 = -device ...
QEMU_BOOTCODES ?=
QEMU_EXTRA     ?=
# A sound card, and what the guest plays in QEMU_AUDIO_WAV:
#   wav     the guest can only play
#   cables  it can also record. Alone, it hears itself; each of two guests
#           hears the other. Needs pulseaudio and pulseaudio-utils
# QEMU_PEERS_AUDIO is for several guests, if they need another one. What each
# plays is then in $(QEMU_PEERS_DIR)/peer-N/audio.wav.
QEMU_AUDIO       ?=
QEMU_PEERS_AUDIO ?= $(QEMU_AUDIO)
QEMU_AUDIO_WAV  = $(QEMU_BUILD_DIR)/qemu-test/audio.wav
# $(QEMU_HEARD) --min-seconds 5 $(QEMU_AUDIO_WAV): was something played?
QEMU_HEARD      = $(QEMU_LAB)/film/heard.sh

# What boots: a folder with vmlinuz and core.gz. The lab downloads the
# official Tiny Core 17.1 there; or, with QEMU_TINYCORE_SOURCES, the system
# that this file lists (tinycore/download.sh). If you set QEMU_TINYCORE,
# the folder is yours to fill.
QEMU_TINYCORE_SOURCES ?=
qemu_own_tinycore     := $(QEMU_TINYCORE)
QEMU_TINYCORE         ?= $(QEMU_CACHE_DIR)/$(if $(QEMU_TINYCORE_SOURCES),$(basename $(notdir $(QEMU_TINYCORE_SOURCES))),tinycore)

# ---------------------------------------------------------------
# The film

QEMU_VIDEO        ?= $(QEMU_BUILD_DIR)/qemu-video.mp4
QEMU_PEERS_VIDEO  ?= $(QEMU_BUILD_DIR)/qemu-peers-video.mp4
# Pictures a second, in the recording and in the film.
QEMU_VIDEO_FPS    ?= 12
# h264, or mpeg4 for a player on an old computer.
QEMU_VIDEO_CODEC  ?= h264
# Where it starts and stops: a part of a line "== ..." that the test prints.
QEMU_VIDEO_START  ?=
QEMU_VIDEO_END    ?=
# WIDTHxHEIGHT[+X+Y]: a part of the screen.
QEMU_VIDEO_CROP   ?=
# How many sounds there should be, with silence between them. A guest that
# is too slow cuts one in pieces, and make then says so. For qemu-video.
QEMU_VIDEO_SOUNDS ?=

# ---------------------------------------------------------------
# Where things go

QEMU_BUILD_DIR ?= build
QEMU_CACHE_DIR ?= cache/qemu
# The folder that becomes the guest's disk (extensions/probe.sh).
QEMU_DISK       = $(QEMU_BUILD_DIR)/qemu-disk
# Each boot has a folder with its results, always the same: output.txt,
# serial.log, artifacts/ (what the test left in $TCZ_ARTIFACTS), audio.wav,
# screen.png after a timeout.
QEMU_RESULTS    = $(QEMU_BUILD_DIR)/qemu-test
QEMU_ALONE_DIR  = $(QEMU_BUILD_DIR)/qemu-alone
QEMU_PEERS_DIR  = $(QEMU_BUILD_DIR)/qemu-peers

# ---------------------------------------------------------------

ifeq ($(filter yes no,$(TEST_LOAD)),)
$(error TEST_LOAD is yes or no, not "$(TEST_LOAD)")
endif
ifeq ($(filter yes no,$(TEST_SCREEN)),)
$(error TEST_SCREEN is yes or no, not "$(TEST_SCREEN)")
endif
ifeq ($(filter h264 mpeg4,$(QEMU_VIDEO_CODEC)),)
$(error QEMU_VIDEO_CODEC is h264 or mpeg4, not "$(QEMU_VIDEO_CODEC)")
endif
qemu_unknown = $(filter-out wav cables,$(QEMU_AUDIO) $(QEMU_PEERS_AUDIO))
$(if $(qemu_unknown),$(error QEMU_AUDIO and QEMU_PEERS_AUDIO are wav, cables or empty, not "$(qemu_unknown)"))
# The names, for a recipe: they may exist only by then.
qemu_names = $(or $(strip $(QEMU_EXTENSIONS)),$(error set QEMU_EXTENSIONS, the names of your extensions in $(QEMU_EXTENSIONS_DIR), before including $(QEMU_LAB)/extensions.mk))
qemu_not_mine = $(filter-out $(QEMU_EXTENSIONS),$(TEST_ALONE) $(BOOT))
qemu_check_names = $(if $(qemu_not_mine),$(error TEST_ALONE and BOOT take names of QEMU_EXTENSIONS, and "$(qemu_not_mine)" isn't one))
$(if $(strip $(QEMU_EXTENSIONS)),$(qemu_check_names))

# $(call qemu_probe,DIR,SCRIPT,NAMES,VARIABLES): the folder for a boot.
qemu_probe = LAB_CACHE='$(QEMU_CACHE_DIR)' $(QEMU_LAB)/extensions/probe.sh -t $(2) -k $(QEMU_TINYCORE)/vmlinuz \
  $(foreach file,$(TEST_FILES),-f $(file)) $(foreach dir,$(QEMU_LOCAL_DIRS),-l $(dir)) \
  $(foreach variable,$(QEMU_VARIABLES) $(4),-v '$(variable)') -n '$(TEST_DEPS)' \
  $(if $(filter no,$(TEST_LOAD)),-L) $(if $(filter yes,$(TEST_XKEYS)),-x) \
  $(1) $(foreach name,$(3),$(QEMU_EXTENSIONS_DIR)/$(name).tcz)
# The computer, for a command to put after it: settings in the environment.
qemu_computer = $(if $(QEMU_CPU),CPU=$(QEMU_CPU)) $(if $(QEMU_RAM),RAM=$(QEMU_RAM)) TIMEOUT=$(QEMU_TIMEOUT)
# And boot/qemu.sh's arguments, but for the probe. Several guests have their
# own network.
qemu_boots = -m $(QEMU_MACHINE) $(if $(filter yes,$(TEST_SCREEN)),-t) $(if $(QEMU_BOOTCODES),-a '$(QEMU_BOOTCODES)') $(if $(QEMU_EXTRA),-x '$(QEMU_EXTRA)') \
  $(QEMU_TINYCORE)/vmlinuz $(QEMU_TINYCORE)/core.gz
# $(call qemu_card,AUDIO): boot/qemu.sh's option for that sound card.
qemu_card = $(if $(filter wav,$(1)),-p)$(if $(filter cables,$(1)),-c)
qemu_film = FPS='$(QEMU_VIDEO_FPS)' FROM='$(QEMU_VIDEO_START)' TO='$(QEMU_VIDEO_END)' CROP='$(QEMU_VIDEO_CROP)' CODEC='$(QEMU_VIDEO_CODEC)'

.PHONY: qemu-tinycore qemu-disk qemu-test qemu-test-alone qemu-test-peers qemu-boot qemu-video qemu-video-peers qemu-shell test

ifeq ($(strip $(qemu_own_tinycore)),)
qemu-tinycore: ## Download the Tiny Core that the tests boot
	$(QEMU_LAB)/tinycore/download.sh $(QEMU_TINYCORE) $(QEMU_TINYCORE_SOURCES)
else
qemu-tinycore: ## Check that QEMU_TINYCORE has a system to boot
	@[ -f $(QEMU_TINYCORE)/vmlinuz ] && [ -f $(QEMU_TINYCORE)/core.gz ] || { echo "$(QEMU_TINYCORE) needs a vmlinuz and a core.gz" >&2; exit 1; }
endif

qemu-disk: $(QEMU_NEEDS) $(TEST_FILES) qemu-tinycore
	$(call qemu_probe,$(QEMU_DISK),$(TEST_SCRIPT),$(qemu_names))

qemu-test: qemu-disk ## Boot Tiny Core in QEMU, load the extensions, run TEST_SCRIPT
	$(qemu_computer) $(QEMU_LAB)/boot/qemu.sh -d $(QEMU_RESULTS) -n $(QEMU_NETWORK) $(call qemu_card,$(QEMU_AUDIO)) $(qemu_boots) $(QEMU_DISK)

# $(call qemu_alone,NAMES,DIR): a boot for each, with a disk of its own,
# which holds that extension and what its .dep brings. The others are found
# beside it, if the .dep names them.
define qemu_alone
	$(qemu_check_names)@set -e; for name in $(1); do \
	  echo "== $$name alone, in $(2)/$$name"; \
	  $(call qemu_probe,$(2)/$$name/disk,$(TEST_SCRIPT),$$name,TCZ_ALONE='$$name'); \
	  $(qemu_computer) $(QEMU_LAB)/boot/qemu.sh -d $(2)/$$name -n $(QEMU_NETWORK) $(call qemu_card,$(QEMU_AUDIO)) $(qemu_boots) $(2)/$$name/disk; \
	done
endef

qemu-test-alone: qemu-test ## Boot again for each of TEST_ALONE, with only what its .dep brings
	$(call qemu_alone,$(TEST_ALONE),$(QEMU_ALONE_DIR))

# Not QEMU_NEEDS: it would be made again, and a boot meant for what was
# tested would get something else.
qemu-boot: $(TEST_FILES) qemu-tinycore ## One more boot of BOOT, as it is, with this command line's settings
	@[ -n "$(strip $(BOOT))" ] || { echo "qemu-boot: name an extension: make qemu-boot BOOT=$(firstword $(QEMU_EXTENSIONS)) QEMU_CPU=pentium2" >&2; exit 1; }
	$(call qemu_alone,$(BOOT),$(BOOT_DIR))

qemu-peers-disk: $(QEMU_NEEDS) $(TEST_FILES) qemu-tinycore
	@[ -n "$(PEERS_TEST_SCRIPT)" ] || { echo "set PEERS_TEST_SCRIPT, the script that every guest runs" >&2; exit 1; }
	$(call qemu_probe,$(QEMU_BUILD_DIR)/qemu-peers-disk,$(PEERS_TEST_SCRIPT),$(qemu_names))
.PHONY: qemu-peers-disk

qemu-test-peers: qemu-peers-disk ## Boot QEMU_PEERS guests on one network, each running PEERS_TEST_SCRIPT
	$(qemu_computer) $(QEMU_LAB)/boot/peers.sh $(QEMU_PEERS) $(QEMU_PEERS_DIR) $(call qemu_card,$(QEMU_PEERS_AUDIO)) $(qemu_boots) $(QEMU_BUILD_DIR)/qemu-peers-disk

test: qemu-test qemu-test-alone $(if $(strip $(PEERS_TEST_SCRIPT)),qemu-test-peers) ## Every test in QEMU

# film/film.sh boots as boot/qemu.sh does, and makes the film even when the
# test fails: that's when one wants to see it.
qemu-video: qemu-disk ## Film the test, with its sound: QEMU_VIDEO
	$(qemu_computer) $(qemu_film) SOUNDS='$(QEMU_VIDEO_SOUNDS)' KEEP=$(QEMU_RESULTS) \
	  $(QEMU_LAB)/film/film.sh $(QEMU_VIDEO) $(call qemu_card,$(QEMU_AUDIO)) -n $(QEMU_NETWORK) $(qemu_boots) $(QEMU_DISK)

qemu-video-peers: qemu-peers-disk ## Film the test with several guests, side by side: QEMU_PEERS_VIDEO
	$(qemu_computer) $(qemu_film) PEERS=$(QEMU_PEERS) KEEP=$(QEMU_PEERS_DIR) \
	  $(QEMU_LAB)/film/film.sh $(QEMU_PEERS_VIDEO) $(call qemu_card,$(QEMU_PEERS_AUDIO)) $(qemu_boots) $(QEMU_BUILD_DIR)/qemu-peers-disk

qemu-shell: qemu-disk ## A shell in Tiny Core, with the test's disk
	$(qemu_computer) $(QEMU_LAB)/boot/qemu.sh -i -n $(QEMU_NETWORK) $(qemu_boots) $(QEMU_DISK)

# Plain "make" takes the first target it reads. That one is yours to
# choose, even if it comes after this file.
ifeq ($(.DEFAULT_GOAL),qemu-tinycore)
.DEFAULT_GOAL :=
endif
