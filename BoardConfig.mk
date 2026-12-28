#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Board configuration for the Motorola Moto G15 (lamu) OrangeFox recovery.
# This file is intentionally standalone: it does not inherit the LineageOS
# mt6768-common BoardConfig, vendor/lineage, hardware/mediatek or vendor
# BoardConfigVendor.mk.
#

DEVICE_PATH := device/motorola/lamu

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a-dotprod
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := cortex-a75

# Platform / bootloader
TARGET_BOARD_PLATFORM := mt6768
TARGET_BOOTLOADER_BOARD_NAME := mt6768
TARGET_NO_BOOTLOADER := true

# Recovery lives in vendor_boot; there is no recovery partition.
TARGET_NO_RECOVERY := true
TARGET_NO_KERNEL := true

# Boot image / vendor_boot header
# Values copied from the LineageOS lamu tree and confirmed against the
# VVTAS35.51-158-2 stock vendor_boot header.
BOARD_BOOT_HEADER_VERSION := 4
BOARD_KERNEL_BASE := 0x40078000
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_KERNEL_PAGESIZE := 4096
BOARD_RAMDISK_OFFSET := 0x07c08000
BOARD_KERNEL_TAGS_OFFSET := 0x0bc08000
BOARD_DTB_OFFSET := 0x0bc08000
# androidboot.selinux=permissive:
# Recovery boots enforcing by default. The stock platform SELinux policy labels
# the misc partition "block_device" (file_contexts are not loaded by TWRP), but
# the AIDL boot control HAL (hal_bootctl_default) is only allowed to access
# "misc_block_device". Without permissive the HAL aborts in Init() with
# "failed to stat /dev/block/by-name/misc: Permission denied" and crash-loops.
BOARD_KERNEL_CMDLINE := bootopt=64S3,32N2,64N2 video=HDMI-A-1:1280x800@60 androidboot.selinux=permissive

BOARD_RAMDISK_USE_LZ4 := true
BOARD_USES_GENERIC_KERNEL_IMAGE := true
BOARD_MOVE_GSI_AVB_KEYS_TO_VENDOR_BOOT := true

# DTB is supplied prebuilt from the current stock vendor_boot. DTBO is a
# runtime partition; it is not built here.
TARGET_PREBUILT_DTB := $(DEVICE_PATH)/prebuilt/dtb.img
BOARD_MKBOOTIMG_ARGS += --dtb $(TARGET_PREBUILT_DTB)
BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --pagesize $(BOARD_KERNEL_PAGESIZE)
BOARD_MKBOOTIMG_ARGS += --kernel_offset $(BOARD_KERNEL_OFFSET)
BOARD_MKBOOTIMG_ARGS += --ramdisk_offset $(BOARD_RAMDISK_OFFSET)
BOARD_MKBOOTIMG_ARGS += --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb_offset $(BOARD_DTB_OFFSET)

# Partitions
BOARD_FLASH_BLOCK_SIZE := 262144
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 67108864

# Recovery resources are packed as the vendor_boot recovery fragment.
BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true
BOARD_INCLUDE_RECOVERY_RAMDISK_IN_VENDOR_BOOT := true
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery/root/system/etc/recovery.fstab
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
TARGET_RECOVERY_DENSITY := xhdpi
TARGET_USERIMAGES_USE_F2FS := true
BOARD_USES_METADATA_PARTITION := true

# Display / UI
TARGET_SCREEN_WIDTH := 1080
TARGET_SCREEN_HEIGHT := 2400
TARGET_SCREEN_DENSITY := 400

# Verified boot (test keys; bootloader is expected to be unlocked)
BOARD_AVB_ENABLE := true
BOARD_AVB_ALGORITHM := SHA256_RSA2048
BOARD_AVB_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_VENDOR_BOOT_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_VENDOR_BOOT_ALGORITHM := SHA256_RSA2048
BOARD_AVB_VENDOR_BOOT_ROLLBACK_INDEX := 1
BOARD_AVB_VENDOR_BOOT_ROLLBACK_INDEX_LOCATION := 4
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3

# Chained vbmeta rollback index locations. Soong's fsgen rejects location 0,
# so give every chained partition a non-zero location (standard AOSP layout).
BOARD_AVB_BOOT_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_BOOT_ALGORITHM := SHA256_RSA2048
BOARD_AVB_BOOT_ROLLBACK_INDEX := 1
BOARD_AVB_BOOT_ROLLBACK_INDEX_LOCATION := 1

BOARD_AVB_VBMETA_SYSTEM := system system_ext product
BOARD_AVB_VBMETA_SYSTEM_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_VBMETA_SYSTEM_ALGORITHM := SHA256_RSA2048
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := 1
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX_LOCATION := 2

BOARD_AVB_VBMETA_VENDOR := vendor
BOARD_AVB_VBMETA_VENDOR_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_VBMETA_VENDOR_ALGORITHM := SHA256_RSA2048
BOARD_AVB_VBMETA_VENDOR_ROLLBACK_INDEX := 1
BOARD_AVB_VBMETA_VENDOR_ROLLBACK_INDEX_LOCATION := 3

# TWRP / OrangeFox
TW_THEME := portrait_hdpi
# 30 instead of the default 60: the GUI is software-rendered (no GPU/DVFS
# driver in the recovery ramdisk) and the 2026-12-01 device diag measured the
# GUI main thread at 100% of one core at idle with TW_FRAMERATE=60. The panel
# is a 60 Hz VDO (dsi_panel_boe_icnl9922c); 30 FPS halves the loop cost and
# the MTK DRM commit churn ("correct invalid hrt" ~17/s in dmesg).
TW_FRAMERATE := 30
TW_DEVICE_VERSION := lamu-phase1
TW_LOAD_VENDOR_BOOT_MODULES := true
# Only the chipone-tddi driver must be requested. Loading nt36xxx_tp,
# omnivision_tcm and tp_ilitek as well makes them claim the shared SPI2.0
# DT node (compatible "chipone-tddi") first, remove the device, and prevent
# the real chipone driver from probing.
TW_LOAD_VENDOR_MODULES := "chipone_tddi.ko"
TW_BRIGHTNESS_PATH := "/sys/class/leds/lcd-backlight/brightness"
# Real scale measured on the device (2026-12-01 diag): max_brightness is 255.
# With 2048/1024 the led driver clamped every value to 255 and the backlight
# sat at 100% permanently, wasting power and adding heat.
TW_MAX_BRIGHTNESS := 255
TW_DEFAULT_BRIGHTNESS := 128
TW_INCLUDE_REPACKTOOLS := true
TW_INCLUDE_FASTBOOTD := true
TW_INCLUDE_RESETPROP := true
TW_INCLUDE_LIBRESETPROP := true
TW_INCLUDE_FUSE_EXFAT := true
TW_INCLUDE_NTFS_3G := true
TW_EXCLUDE_APEX := true
TW_NO_FASTBOOT_BOOT := true
# Starting MTP switches USB through "none", which stops adbd. The lamu
# recovery gadget has no MTP endpoint, so keep MTP disabled until it is wired.
TW_EXCLUDE_MTP := true
# Bring-up: the MTK DRM blank path leaves a white frame and the framerate is
# low, so disable screen blank/timeout until the display path is validated.
TW_NO_SCREEN_BLANK := true
TW_NO_SCREEN_TIMEOUT := true
# The MTK legacy CPU thermal stack (thermal_monitor.ko, SSPM-dependent) lives
# in vendor_dlkm and is not loaded in the recovery ramdisk, so /sys/class/
# thermal has no CPU zone (2026-12-01 diag: only charger and battery zones).
# Instead of hiding the temperature, show the BATTERY temperature, which is
# valid and what the user cares about for heat. Use
# /sys/class/thermal/thermal_zone7/temp ("battery", millidegrees) because TWRP
# divides the raw value by 1000; /sys/class/power_supply/battery/temp is in
# tenths of a degree and would read as 0C. It is battery temp, NOT CPU temp:
# real CPU temperature requires thermal_monitor.ko + SSPM from vendor_dlkm
# (future phase). Zone index 7 was stable across boots of the stock platform
# ramdisk; re-check if the platform fragment ever changes.
TW_CUSTOM_CPU_TEMP_PATH := /sys/class/thermal/thermal_zone7/temp
TARGET_USES_LOGD := true
TWRP_INCLUDE_LOGCAT := true
TARGET_USES_MKE2FS := true

# Build tolerance for the minimal recovery tree. Keep these scoped and
# documented; remove them once the first build proves they are unnecessary.
ALLOW_MISSING_DEPENDENCIES := true
BUILD_BROKEN_DUP_RULES := true
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true
