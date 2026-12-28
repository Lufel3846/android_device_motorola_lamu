#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# OrangeFox build-time variables for the Motorola Moto G15 (lamu).
# vendor/recovery/OrangeFox_A16.sh reads FOX_* from the build environment.
#

FDEVICE="lamu"

fox_get_target_device() {
    local src=""
    if [ -n "${ZSH_VERSION:-}" ]; then
        src="${(%):-%x}"
    elif [ -n "${BASH_VERSION:-}" ]; then
        src="${BASH_SOURCE[0]}"
    else
        src="$0"
    fi

    if echo "$src" | grep -q "$FDEVICE"; then
        FOX_BUILD_DEVICE="$FDEVICE"
    elif [ -n "${BASH_VERSION:-}" ] && set | grep BASH_ARGV | grep -q -w "$FDEVICE"; then
        FOX_BUILD_DEVICE="$FDEVICE"
    elif echo "$* $0" | grep -q -w "$FDEVICE"; then
        FOX_BUILD_DEVICE="$FDEVICE"
    fi
}

if [ -z "${1:-}" ] && [ -z "${FOX_BUILD_DEVICE:-}" ]; then
    fox_get_target_device "$@"
fi

if [ "${1:-}" = "$FDEVICE" ] || [ "${FOX_BUILD_DEVICE:-}" = "$FDEVICE" ]; then
    export FOX_BUILD_DEVICE=lamu

    # A/B, Virtual A/B, recovery in vendor_boot
    export FOX_AB_DEVICE=1
    export FOX_VIRTUAL_AB_DEVICE=1
    export FOX_VENDOR_BOOT_RECOVERY=1

    # For the first bring-up, flash the full vendor_boot image from OUT.
    # The zip installer may use ramdisk-only mode later after validation.
    export FOX_INSTALLER_VENDOR_BOOT_RAMDISK_INSTALL=0

    # Do not offer "reflash current OrangeFox" until vendor_boot is validated.
    export OF_NO_REFLASH_CURRENT_ORANGEFOX=1
    export OF_FORCE_PREBUILT_KERNEL=1

    # Alternate product names used by some ROMs/zips.
    export TARGET_DEVICE_ALT="lamu,lamul"

    # Use the current stock vendor_boot as the reference platform if it is
    # present in the checkout. It is deliberately not committed (64 MiB).
    # Copy the local file to this path before the boot-validation phase:
    #   device/motorola/lamu/stock/vendor_boot.img
    #
    # The OrangeFox reference graft repacks with the *stock* header (magiskboot
    # repack), so BOARD_KERNEL_CMDLINE is ignored. Recovery must boot permissive
    # for the AIDL boot control HAL to reach the misc partition, so a copy of the
    # reference image with androidboot.selinux=permissive appended to the header
    # cmdline is used. The stock file itself is never modified.
    fox_top="${ANDROID_BUILD_TOP:-$PWD}"
    fox_ref="$fox_top/device/motorola/lamu/stock/vendor_boot.img"
    if [ -f "$fox_ref" ]; then
        fox_ref_patched="$fox_top/device/motorola/lamu/stock/vendor_boot-permissive.img"
        if python3 "$fox_top/device/motorola/lamu/tools/patch_vendor_boot_cmdline.py" \
                "$fox_ref" "$fox_ref_patched" androidboot.selinux=permissive; then
            export FOX_REFERENCE_VENDOR_BOOT_IMAGE="$fox_ref_patched"
        else
            export FOX_REFERENCE_VENDOR_BOOT_IMAGE="$fox_ref"
            echo "W: could not patch reference cmdline; using unmodified reference"
        fi
        echo "I: using reference vendor_boot: $FOX_REFERENCE_VENDOR_BOOT_IMAGE"
    else
        unset FOX_REFERENCE_VENDOR_BOOT_IMAGE
        echo "I: reference vendor_boot not found; compile-only mode (no stock platform graft)"
    fi

    export LC_ALL=C
else
    if [ -z "${FOX_BUILD_DEVICE:-}" ] && [ -z "${BASH_SOURCE:-}" ] && [ -z "${ZSH_VERSION:-}" ]; then
        echo "W: This script requires bash or zsh. Not processing $FDEVICE"
    fi
fi