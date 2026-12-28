#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Product definition for OrangeFox Recovery on the Motorola Moto G15 (lamu).
# The recovery is built into the vendor_boot recovery fragment.
#

# AOSP base
$(call inherit-product, $(SRC_TARGET_DIR)/product/languages_full.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)

# Device-specific recovery configuration
$(call inherit-product, device/motorola/lamu/device.mk)

# OrangeFox / TWRP common configuration
$(call inherit-product, vendor/twrp/config/common.mk)

# OrangeFox device build variables (OF_* namespace)
$(call inherit-product, device/motorola/lamu/fox_lamu.mk)

# Virtual A/B with vendor ramdisk. Compression/snapuserd is deferred to the
# OTA/storage phase; this first product only needs the vendor_boot layout.
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/launch_with_vendor_ramdisk.mk)

# FUSE emulated storage for /sdcard
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)

PRODUCT_NAME := twrp_lamu
PRODUCT_DEVICE := lamu
PRODUCT_BRAND := motorola
PRODUCT_MODEL := moto g15
PRODUCT_MANUFACTURER := motorola
PRODUCT_PLATFORM := mt6768

# Recovery is in vendor_boot; hide recovery-partition-only actions.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.twrp.vendor_boot=true