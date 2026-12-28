#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Recovery-in-vendor_boot build workaround.
#
# On AOSP 16, the recovery ramdisk staging rule runs:
#
#   rsync -a --exclude=sdcard $(IGNORE_RECOVERY_SEPOLICY) ... \
#       $(TARGET_ROOT_OUT) $(TARGET_RECOVERY_OUT)
#
# The AOSP root has `vendor -> /system/vendor` as a symlink. At the same time,
# recovery sepolicy/health rules install real files under
# `$(TARGET_RECOVERY_OUT)/root/vendor/etc/...`. rsync then refuses to replace
# the non-empty `vendor` directory with the symlink:
#
#   could not make way for new symlink: root/vendor
#   cannot delete non-empty directory: root/vendor
#
# Exclude `/vendor` from that rsync. The recovery still works: TWRP mounts the
# vendor partition at /vendor at runtime, and the recovery-specific files under
# recovery/root/vendor remain in place.
#
# This patch touches only the local build checkout. Re-run after `repo sync`.
# Usage: tools/patch_recovery_rsync.sh [build_top]
#
set -euo pipefail

TOP="${1:-$(pwd)}"
MK="$TOP/build/make/core/Makefile"

if [ ! -f "$MK" ]; then
    echo "E: $MK not found" >&2
    exit 1
fi

if grep -q -- '--exclude=sdcard --exclude=vendor' "$MK"; then
    echo "already patched: $MK"
    exit 0
fi

if ! grep -q -- 'rsync -a --exclude=sdcard $(IGNORE_RECOVERY_SEPOLICY)' "$MK"; then
    echo "E: expected rsync line not found in $MK" >&2
    exit 1
fi

sed -i 's|rsync -a --exclude=sdcard \$(IGNORE_RECOVERY_SEPOLICY)|rsync -a --exclude=sdcard --exclude=vendor $(IGNORE_RECOVERY_SEPOLICY)|' "$MK"

echo "patched $MK"
grep -n -- '--exclude=sdcard --exclude=vendor' "$MK" | head -1