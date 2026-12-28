#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Static validation for the lamu OrangeFox device tree.
# This is NOT a build test and does NOT prove boot compatibility.

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

FAIL=0
WARN=0

ok()   { printf '  OK   %s\n' "$*"; }
warn() { printf '  WARN %s\n' "$*"; WARN=$((WARN + 1)); }
err()  { printf '  FAIL %s\n' "$*"; FAIL=$((FAIL + 1)); }

section() { printf '\n[%s]\n' "$*"; }

section "files"
for file in \
    Android.mk AndroidProducts.mk BoardConfig.mk device.mk fox_lamu.mk \
    twrp_lamu.mk vendorsetup.sh README.md AGENTS.md NOTICE \
    prebuilt/dtb.img prebuilt/SHA256SUMS prebuilt/chipone_tddi.ko \
    recovery/root/init.recovery.mt6768.rc \
    recovery/root/init.recovery.usb.rc \
    recovery/root/ueventd.rc \
    recovery/root/system/etc/recovery.fstab \
    recovery/root/system/etc/twrp.flags \
    local_manifests/lamu.xml \
    tools/vendor_boot_info.py; do
    if [ -f "$file" ]; then ok "$file"; else err "missing $file"; fi
done

if [ -f tools/static_check.sh ]; then ok "tools/static_check.sh"; else err "missing tools/static_check.sh"; fi

section "prebuilt DTB"
if [ -f prebuilt/dtb.img ]; then
    if (cd prebuilt && sha256sum -c SHA256SUMS >/dev/null 2>&1); then
        ok "prebuilt/dtb.img SHA-256 matches prebuilt/SHA256SUMS"
    else
        err "prebuilt/dtb.img SHA-256 mismatch"
    fi
    size=$(stat -c '%s' prebuilt/dtb.img)
    if [ "$size" = 145094 ]; then ok "prebuilt/dtb.img size = 145094"; else warn "prebuilt/dtb.img size = $size (expected 145094)"; fi
else
    err "prebuilt/dtb.img missing"
fi

section "product and lunch"
if grep -q 'PRODUCT_NAME := twrp_lamu' twrp_lamu.mk; then ok "PRODUCT_NAME=twrp_lamu"; else err "PRODUCT_NAME mismatch"; fi
if grep -q 'PRODUCT_DEVICE := lamu' twrp_lamu.mk; then ok "PRODUCT_DEVICE=lamu"; else err "PRODUCT_DEVICE mismatch"; fi
if grep -q 'twrp_lamu-bp2a-eng' AndroidProducts.mk; then ok "lunch target twrp_lamu-bp2a-eng"; else err "lunch target missing"; fi

section "vendor_boot flags"
for needle in \
    'BOARD_BOOT_HEADER_VERSION := 4' \
    'BOARD_INCLUDE_RECOVERY_RAMDISK_IN_VENDOR_BOOT := true' \
    'BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true' \
    'TARGET_NO_KERNEL := true' \
    'TARGET_NO_RECOVERY := true' \
    'BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 67108864'; do
    if grep -q "$needle" BoardConfig.mk; then ok "$needle"; else err "missing: $needle"; fi
done

section "forbidden Lineage/ROM includes"
if grep -R -n -E '^[[:space:]]*include[[:space:]]+.*(device/mediatek/sepolicy_vndr|vendor/lineage|BoardConfigVendor\.mk|mt6768-common/BoardConfigCommon\.mk|mt6768\.mk)' \
        --include='*.mk' .; then
    err "found forbidden include in a makefile"
else
    ok "no forbidden Lineage/ROM includes in makefiles"
fi

section "fstab"
FSTAB=recovery/root/system/etc/recovery.fstab
if [ -f "$FSTAB" ]; then
    # The file is the stock VVTAS35.51-158-2 fstab (stock SHA
    # cbb5aeb53938950938ca6125e4e3d7989fa817eaf70f4bc585c6f451e8c3446d) with the
    # two /devices/... voldmanaged storage lines removed (they duplicate
    # /external_sd and /usbstorage from twrp.flags as /auto0//auto1).
    if [ "$(sha256sum "$FSTAB" | cut -d' ' -f1)" = "5d303d4cde75b4fd773e440fe8f911daf17e3d63321016029acf49619eedec63" ]; then
        ok "recovery.fstab matches the recorded adapted fstab"
    else
        err "recovery.fstab differs from the recorded adapted SHA-256"
    fi
    for entry in '/data' '/metadata' 'vendor_dlkm' 'system_dlkm' 'odm_dlkm'; do
        if grep -q -- "$entry" "$FSTAB"; then ok "fstab entry $entry"; else err "fstab missing $entry"; fi
    done
    if grep -q '^/devices/' "$FSTAB"; then
        err "fstab still has /devices/ storage lines (duplicates twrp.flags storage)"
    else
        ok "no /devices/ storage lines (no /auto0//auto1 duplicates)"
    fi
    bad=$(awk 'BEGIN{bad=0} /^[[:space:]]*#/ {next} NF && NF<5 {bad++} END{print bad}' "$FSTAB")
    if [ "$bad" = 0 ]; then ok "fstab rows have at least 5 columns"; else err "$bad fstab rows have fewer than 5 columns"; fi
fi

section "twrp.flags"
FLAGS=recovery/root/system/etc/twrp.flags
if [ -f "$FLAGS" ]; then
    for entry in '/boot' '/init_boot' '/vendor_boot' '/dtbo' '/vbmeta' '/misc'; do
        if grep -q -- "^$entry[[:space:]]" "$FLAGS"; then ok "twrp.flags entry $entry"; else err "twrp.flags missing $entry"; fi
    done
    # /super must NOT be declared: Setup_Super_Partition() creates it and the
    # manual entry would win Find_Partition_By_Path without backup=1.
    if grep -q -- '^/super[[:space:]]' "$FLAGS"; then
        err "twrp.flags declares /super (duplicate of Setup_Super_Partition, loses backup)"
    else
        ok "twrp.flags does not declare /super"
    fi
    # nvram is not slotted: nvram_a/b do not exist.
    if grep -- '^/nvram[[:space:]]' "$FLAGS" | grep -q 'slotselect'; then
        err "twrp.flags /nvram has slotselect (nvram_a/b do not exist)"
    else
        ok "twrp.flags /nvram has no slotselect"
    fi
    for entry in '/nvdata' '/nvcfg' '/protect_f' '/protect_s'; do
        if grep -- "^$entry[[:space:]]" "$FLAGS" | awk '{print $2}' | grep -q '^emmc$'; then
            ok "twrp.flags $entry is emmc (raw image, backup-only)"
        else
            err "twrp.flags $entry is not emmc (must not be mountable/wipeable)"
        fi
    done
fi

section "USB init"
if grep -q 'sys.usb.controller "musb-hdrc"' recovery/root/init.recovery.mt6768.rc; then ok "musb-hdrc controller"; else err "musb-hdrc controller missing"; fi
if grep -q 'sys.usb.ffs.aio_compat 0' recovery/root/init.recovery.mt6768.rc; then ok "aio_compat 0"; else warn "aio_compat 0 not found"; fi

section "preloader nodes"
RC=recovery/root/init.recovery.mt6768.rc
if grep -vE '^[[:space:]]*#' "$RC" | grep -qE 'symlink[[:space:]]+/dev/block/mmcblk0boot'; then
    err "preloader_raw symlinked to a raw boot region (an OTA would overwrite EMMC_BOOT)"
else
    ok "no raw symlink to mmcblk0boot0/boot1"
fi
if grep -q 'start lamu_preloader_dm' "$RC" && grep -q 'lamu_preloader_dm' device.mk; then
    ok "lamu_preloader_dm is packaged and started"
else
    err "lamu_preloader_dm is not packaged or not started"
fi

section "vendorsetup"
if grep -q 'export FOX_VENDOR_BOOT_RECOVERY=1' vendorsetup.sh; then ok "FOX_VENDOR_BOOT_RECOVERY=1"; else err "FOX_VENDOR_BOOT_RECOVERY missing"; fi
if grep -q 'export FOX_VIRTUAL_AB_DEVICE=1' vendorsetup.sh; then ok "FOX_VIRTUAL_AB_DEVICE=1"; else err "FOX_VIRTUAL_AB_DEVICE missing"; fi
if grep -q 'FOX_REFERENCE_VENDOR_BOOT_IMAGE' vendorsetup.sh; then ok "reference vendor_boot hook present"; else warn "reference vendor_boot hook missing"; fi

section "local manifest"
if python3 - "$ROOT/local_manifests/lamu.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET
ET.parse(sys.argv[1])
PY
then
    ok "local_manifests/lamu.xml is valid XML"
else
    err "local_manifests/lamu.xml is invalid XML"
fi
for rev in 6ff54739b601bd8de21281d1dd7a1f8c706e141e 19f5d79098cccb3573f79a4451a59a346e0814d5; do
    if grep -q "$rev" local_manifests/lamu.xml; then ok "pinned vendor revision ${rev:0:7}"; else err "missing vendor revision ${rev:0:7}"; fi
done

section "shell and python syntax"
if bash -n vendorsetup.sh; then ok "vendorsetup.sh syntax"; else err "vendorsetup.sh syntax"; fi
if bash -n tools/static_check.sh; then ok "tools/static_check.sh syntax"; else err "tools/static_check.sh syntax"; fi
if python3 -m py_compile tools/vendor_boot_info.py; then ok "vendor_boot_info.py syntax"; else err "vendor_boot_info.py syntax"; fi

section "reference vendor_boot (optional)"
VB="${VENDOR_BOOT_IMAGE:-$ROOT/../vendor_boot.img}"
if [ -f "$VB" ]; then
    if python3 tools/vendor_boot_info.py --image "$VB" --expect-header 4 --json >/tmp/lamu-vb-info.json; then
        ok "reference vendor_boot header v4: $VB"
        size=$(stat -c '%s' "$VB")
        if [ "$size" -le 67108864 ]; then ok "reference vendor_boot size $size <= 67108864"; else err "reference vendor_boot too large: $size"; fi
        if grep -q '"type_name": "RECOVERY"' /tmp/lamu-vb-info.json; then ok "reference vendor_boot has RECOVERY fragment"; else err "reference vendor_boot has no RECOVERY fragment"; fi
        vb_dtb=$(python3 -c "import json; print(json.load(open('/tmp/lamu-vb-info.json'))['dtb_sha256'])")
        prebuilt_dtb=$(sha256sum prebuilt/dtb.img | cut -d' ' -f1)
        if [ "$vb_dtb" = "$prebuilt_dtb" ]; then ok "prebuilt DTB matches reference vendor_boot DTB"; else err "prebuilt DTB does not match reference vendor_boot DTB"; fi
        if [ "$(sha256sum "$VB" | cut -d' ' -f1)" = "12212c6c27b8f21fb9c3f939bb169299d9a2cece250ccfbafbd19a733e501c26" ]; then
            ok "reference vendor_boot SHA-256 is the recorded VVTAS35.51-158-2 image"
        else
            warn "reference vendor_boot SHA-256 differs from the recorded VVTAS35.51-158-2 image"
        fi
    else
        err "reference vendor_boot failed header validation"
    fi
else
    warn "reference vendor_boot not found at $VB (set VENDOR_BOOT_IMAGE to validate it)"
fi

section "vendor blobs (optional)"
if [ -f "$ROOT/../vendor/motorola/mt6768-common/proprietary/recovery/root/vendor/firmware/chipone_firmware.bin" ]; then
    ok "chipone firmware present in TheMuppets common vendor tree"
else
    warn "chipone firmware not present; device.mk wildcard keeps it optional"
fi
if [ -f "$ROOT/../vendor/motorola/mt6768-common/proprietary/vendor/bin/hw/android.hardware.security.keymint@3.0-service.trustonic" ]; then
    ok "KeyMint Trustonic binary present"
else
    warn "KeyMint Trustonic binary not present (needed for decryption)"
fi

section "git hygiene"
if [ -d .git ]; then
    if git ls-files | grep -E '(^|/)vendor_boot\.img$|(^|/)radio/' | grep -q .; then
        err "tracked vendor_boot/radio binary"
    else
        ok "no tracked vendor_boot/radio binaries"
    fi
    # chipone_tddi.ko is an explicitly whitelisted GPL kernel module binary
    # (Chipone TDDI touch driver, prebuilt/chipone_tddi.ko) — see
    # docs/TECNICO.md. Any OTHER tracked .ko is a failure.
    if git ls-files | grep -E '\.ko$' | grep -vE 'chipone_tddi\.ko$' | grep -q .; then
        err "tracked unexpected .ko binary (only chipone_tddi.ko is allowed)"
    else
        ok "tracked .ko set is exactly the whitelisted chipone_tddi.ko"
    fi
    if git diff --check >/dev/null 2>&1; then ok "git diff --check"; else warn "git diff --check reported whitespace issues"; fi
else
    warn "not a git repository"
fi

section "touch module"
KO=prebuilt/chipone_tddi.ko
if [ -f "$KO" ]; then
    if (cd prebuilt && sha256sum -c SHA256SUMS >/dev/null 2>&1); then
        ok "prebuilt/chipone_tddi.ko SHA-256 matches prebuilt/SHA256SUMS"
    else
        err "prebuilt/chipone_tddi.ko SHA-256 mismatch"
    fi
    if grep -q 'root/lib/modules/chipone_tddi.ko' device.mk; then
        ok "device.mk copies chipone_tddi.ko into the recovery ramdisk /lib/modules"
    else
        err "device.mk missing the chipone_tddi.ko recovery copy"
    fi
    if grep -q 'chipone_firmware.bin' device.mk; then
        ok "device.mk keeps the chipone firmware copy"
        if grep -q '^    insmod /lib/modules/chipone_tddi.ko' recovery/root/init.recovery.mt6768.rc; then
            ok "init loads the embedded chipone_tddi.ko"
        else
            err "init does not insmod the embedded chipone_tddi.ko"
        fi
    else
        err "device.mk missing the chipone firmware copy"
    fi
else
    err "prebuilt/chipone_tddi.ko missing"
fi

printf '\nSummary: %d failure(s), %d warning(s)\n' "$FAIL" "$WARN"
[ "$FAIL" -eq 0 ]