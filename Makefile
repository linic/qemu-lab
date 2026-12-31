# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: linic <linic@hotmail.ca>
#
# The lab's own tests, and "make push". Nothing here has to be built: run
# the scripts directly. To test your own work, a repository includes
# extensions.mk or core.mk: docs/in-a-repository.md.

include config.mk

.PHONY: check test test-xkeys test-film test-sound test-nfs test-560z push clean

# Reads the scripts and tries what needs no guest. Needs shellcheck,
# python3, ffmpeg and squashfs-tools.
check:
	tests/lint.sh
	tests/heard.sh
	tests/film.sh join
	tests/extensions.sh settings

# Boots Tiny Core, which it downloads once: about ten minutes. Needs what
# README.md says, and qemu-user, gcc, xorriso, isolinux, syslinux-common
# and file.
test: check
	tests/boot.sh
	tests/probes.sh
	tests/extensions.sh test console screen peers

# xkeys, on this computer and in Tiny Core. Needs gcc, libx11-dev and xvfb.
test-xkeys:
	tests/xkeys/on-xvfb.sh
	tests/xkeys/on-xvesa.sh

# Real guests, filmed; keys and the pointer on Xvesa.
test-film:
	tests/film.sh guest hands
	tests/extensions.sh film sound

# An AC97 on its own, a guest that hears itself, then two guests wired to
# each other, and a film of two. Needs pulseaudio and pulseaudio-utils.
test-sound:
	tests/sound.sh
	tests/extensions.sh cables

# Extensions on an NFS share of this computer (docs/network.md):
#   make test-nfs NFS_DIR=/srv/tinycore-nfs
test-nfs:
	NFS_DIR='$(NFS_DIR)' tests/nfs.sh

# The ThinkPad 560Z's sound chip. Needs hardware/cs4237b/build-qemu.sh to
# have run, iasl (acpica-tools), and a kernel with a driver for the chip:
#   make test-560z KERNEL=bzImage INITRD=core.gz
test-560z:
	probes/sound/card.sh cs4237b $(KERNEL) $(INITRD)

# The branch to PROJECT_URL and GITHUB_URL, each then asked whether it has
# it. CREATE=yes makes a project that isn't there, public.
push:
	tools/push.sh $(if $(filter yes,$(CREATE)),--create) $(PROJECT_URL) $(GITHUB_URL)

# The downloads stay, in cache/.
clean:
	rm -rf out
