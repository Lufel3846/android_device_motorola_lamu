#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := device/motorola/lamu

# A/B
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS += \
    boot \
    dtbo \
    init_boot \
    vbmeta \
    vbmeta_system \
    vbmeta_vendor \
    vendor_boot

# Dynamic partitions
PRODUCT_USE_DYNAMIC_PARTITIONS := true
PRODUCT_BUILD_SUPER_PARTITION := false

# API level matching the VVTAS35.51-158-2 firmware
PRODUCT_SHIPPING_API_LEVEL := 35

# Assert
TARGET_OTA_ASSERT_DEVICE := lamu,lamul

# Recovery packages. fastbootd is optional for the very first build; it is
# included here because it is a planned feature and
# is available in the Android 16 AOSP tree.
#
# android.hardware.boot-service.default_recovery is the AOSP AIDL boot control
# HAL (recovery variant). Recovery disables hwservicemanager
# (hwservicemanager.disabled=true), so the binderized HIDL boot services that
# TWRP pulls in (android.hardware.boot@1.0/1.1/1.2-service) are unreachable.
# Without a reachable boot control HAL:
#   - update_engine_sideload aborts ("Error getting bootctrl v1.0 module",
#     "Error initializing the BootControlInterface"), which closes the ADB
#     sideload socket and makes the host report "sideload connection failed:
#     closed" for full OTA zips;
#   - TWRP's own "Set active slot" fails with "Error getting bootctrl module".
# The AIDL service uses /dev/binder (servicemanager runs in recovery) and talks
# to the misc partition, so it works where HIDL does not.
PRODUCT_PACKAGES += \
    fastbootd \
    android.hardware.fastboot@1.0-impl-mock \
    android.hardware.boot-service.default_recovery \
    lamu_preloader_dm

# Recovery ramdisk files
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/recovery/root/init.recovery.mt6768.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.mt6768.rc \
    $(LOCAL_PATH)/recovery/root/init.recovery.usb.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.usb.rc \
    $(LOCAL_PATH)/recovery/root/ueventd.rc:$(TARGET_COPY_OUT_RECOVERY)/root/ueventd.rc \
    $(LOCAL_PATH)/recovery/root/system/etc/twrp.flags:$(TARGET_COPY_OUT_RECOVERY)/root/system/etc/twrp.flags

# Recovery VINTF device manifest for the AIDL boot control HAL.
#
# TWRP recovery ships no /vendor VINTF manifest, so servicemanager reports
# "NULL VINTF MANIFEST!: device" and refuses AIDL service registration. This
# declares android.hardware.boot.IBootControl/default so the boot control HAL
# can register (required by update_engine_sideload and TWRP's BootControlClient).
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/recovery/root/vendor/etc/vintf/manifest.xml:$(TARGET_COPY_OUT_RECOVERY)/root/vendor/etc/vintf/manifest.xml

# libprocessgroup profiles for logd/logcat in recovery
PRODUCT_COPY_FILES += \
    system/core/libprocessgroup/profiles/task_profiles.json:$(TARGET_COPY_OUT_RECOVERY)/root/system/etc/task_profiles.json

# Chipone touch firmware.
#
# The chipone_tddi driver probes the shared SPI2.0 node and creates input2, but
# request_firmware() cannot find chipone_firmware.bin in recovery:
#   input input2: Direct firmware load for chipone_firmware.bin failed -2
# Put it in /lib/firmware inside the recovery fragment (the platform fragment
# already provides /lib/modules; /lib is a real directory, unlike /vendor).
# Files come from the TheMuppets common vendor tree when present.
CHIPONE_FW_DIR := vendor/motorola/mt6768-common/proprietary/recovery/root/vendor/firmware
ifneq ($(wildcard $(CHIPONE_FW_DIR)/chipone_firmware.bin),)
PRODUCT_COPY_FILES += \
    $(CHIPONE_FW_DIR)/chipone_firmware.bin:$(TARGET_COPY_OUT_RECOVERY)/root/lib/firmware/chipone_firmware.bin \
    $(CHIPONE_FW_DIR)/chipone_limit.bin:$(TARGET_COPY_OUT_RECOVERY)/root/lib/firmware/chipone_limit.bin
else
$(warning lamu: chipone firmware not found in $(CHIPONE_FW_DIR); touch will NOT work)
endif

# Chipone touch driver in the recovery ramdisk.
#
# The driver normally lives in the ROM's vendor_dlkm (or /vendor on older
# layouts), loaded by the TWRP module loader from a mounted ROM partition. That
# breaks when no ROM is present in super (e.g. after a full-ROM sideload that
# consumed the source slot — observed 2026-12-01): the recovery boots with no
# touchscreen at all. Embedding the module in the recovery fragment
# makes touch independent of the ROM state. It is loaded by the insmod in
# init.recovery.mt6768.rc: TWRP's own loader cannot load it from /lib/modules,
# because the stock modules.dep there does not list it. The firmware is already
# at /lib/firmware above.
#
# The module is GPL (Chipone TDDI driver) and was extracted from the stock
# firmware's vendor_dlkm; see docs/TECNICO.md. Vermagic 6.6.102 vs the
# running 6.6.127 kernel is accepted by this MTK GKI kernel (verified on
# device: same module loads, chipone-tddi input appears).
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/prebuilt/chipone_tddi.ko:$(TARGET_COPY_OUT_RECOVERY)/root/lib/modules/chipone_tddi.ko