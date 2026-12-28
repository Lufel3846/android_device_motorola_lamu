#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# OrangeFox build variables that belong in the product/BoardConfig namespace.
# FOX_* variables that are read by vendor/recovery/OrangeFox_A16.sh must be
# exported from vendorsetup.sh, not from this file.
#

OF_MAINTAINER := lamu
OF_SCREEN_H := 2400
OF_STATUS_H := 100
OF_STATUS_INDENT_LEFT := 48
OF_STATUS_INDENT_RIGHT := 48
OF_ALLOW_DISABLE_NAVBAR := 0
OF_CLOCK_POS := 1

# Recovery lives in vendor_boot; do not offer reflash actions until the
# vendor_boot repack path is validated on the device.
OF_NO_REFLASH_CURRENT_ORANGEFOX := 1

# Use the prebuilt DTB/vendor_boot platform path.
OF_FORCE_PREBUILT_KERNEL := 1
OF_USE_LZ4_COMPRESSION := 1
OF_USE_GREEN_LED := 0
OF_LOOP_DEVICE_ERRORS_TO_LOG := 1

# Quick backup entries that exist in the stock fstab.
OF_QUICK_BACKUP_LIST := /boot;/vendor_boot;/dtbo;

# Boot control, health HAL and crypto are deferred:
# - OF_USE_AIDL_BOOT_CONTROL
# - TW_INCLUDE_CRYPTO / TW_INCLUDE_CRYPTO_FBE / TW_INCLUDE_FBE_METADATA_DECRYPT
# They require additional hardware/mediatek and Trustonic components and are
# enabled in later phases, not in the first build.

# Battery: OrangeFox documents the default health-HAL battery path as broken
# on MTK (bootable/recovery/orangefox.mk: "health services ... broken on
# Mtk"), and the generic android.hardware.health@2.1-service shipped in the
# recovery ramdisk is disabled by its rc and never starts. The legacy path
# reads /sys/class/power_supply/battery/{capacity,status} directly; the
# mt6358 battery/charger drivers are already loaded from the recovery ramdisk
# (vendor_ramdisk.modules.load.recovery). This shows a real battery level
# instead of the fake default of 100.
OF_USE_LEGACY_BATTERY_SERVICES := 1