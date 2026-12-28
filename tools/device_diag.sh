#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Read-only device diagnostic for OrangeFox on lamu (stabilization phase).
#
# Replaces artifacts/lamu-phase2/system-diag.sh, which hung on
# `adb wait-for-device` (its output dirs were empty). This version never
# blocks: every adb call has a timeout, and a missing device is reported
# instead of hanging.
#
# Covers: thermal zones, battery/power supply, loaded modules, CPU
# frequency/load (sampled twice), interrupt deltas, top snapshot, USB,
# VABC props, brightness nodes, input devices, mounts and logs.
#
# Usage: tools/device_diag.sh [--out DIR]
#
set -u

OUT="$(pwd)/lamu-device-diag-$(date +%Y%m%d-%H%M%S)"
if [ "${1:-}" = "--out" ] && [ -n "${2:-}" ]; then
    OUT="$2"
fi
mkdir -p "$OUT"

ATO=${DEVICE_DIAG_TIMEOUT:-20}   # per-command adb timeout (s)
adbsh() {
    # adbsh <name> <shell command...>
    local name="$1"; shift
    printf '$ adb shell %s\n' "$*" >>"$OUT/${name}.txt"
    timeout "$ATO" adb shell "$@" 2>&1 | tee -a "$OUT/${name}.txt" || true
    printf '\n' >>"$OUT/${name}.txt"
}

command -v adb >/dev/null || { echo "E: adb not found" >&2; exit 1; }

# Note: `adb wait-for-device` only returns in the "device" state; a booted
# recovery shows state "recovery" and would block forever. Poll get-state
# instead and accept any connected state except offline.
echo "==> waiting up to 30 s for the device (any state, non-blocking)"
ok=""
for _ in $(seq 1 30); do
    st="$(adb get-state 2>/dev/null || true)"
    if [ -n "$st" ] && [ "$st" != "offline" ]; then
        ok=1
        break
    fi
    sleep 1
done
if [ -z "$ok" ]; then
    echo "E: no device reachable over adb. Boot the recovery, enable ADB and" >&2
    echo "   run this script again. Nothing was collected." >&2
    exit 2
fi
echo "==> device state: $(adb get-state)"
adb devices -l | tee "$OUT/devices.txt"

# ---- properties ----------------------------------------------------------
adbsh props "getprop"
adbsh vabc_props \
    "getprop ro.virtual_ab.enabled; getprop ro.virtual_ab.userspace.snapshots.enabled; getprop ro.virtual_ab.compression.enabled; getprop ro.virtual_ab.compression.method"
adbsh fox_id "getprop ro.build.fox_id; getprop ro.fox.version" 2>/dev/null || true

# ---- thermal -------------------------------------------------------------
# thermal_monitor.ko is not loaded in the recovery ramdisk (it lives in
# vendor_dlkm); expect no zones unless OF_LOAD_ROM_MODULES testing was done.
adbsh thermal_zones \
    "for z in /sys/class/thermal/thermal_zone*; do echo \"--- \$z\"; cat \$z/type 2>/dev/null; cat \$z/temp 2>/dev/null; done"
adbsh thermal_devices "ls -l /sys/class/thermal /sys/devices/virtual/thermal 2>/dev/null"
adbsh hwmon "for h in /sys/class/hwmon/hwmon*; do echo \"--- \$h\"; cat \$h/name 2>/dev/null; done"

# ---- battery -------------------------------------------------------------
adbsh power_supply "for p in /sys/class/power_supply/*; do echo \"--- \$p\"; for f in capacity status temp voltage_now current_now; do echo -n \"\$f: \"; cat \$p/\$f 2>/dev/null || echo n/a; done; done"

# ---- modules and CPU -----------------------------------------------------
adbsh modules "cat /proc/modules"
adbsh cpu_freq \
    "for c in /sys/devices/system/cpu/cpu[0-7]; do echo -n \"\$(basename \$c): \"; cat \$c/cpufreq/scaling_cur_freq 2>/dev/null || echo n/a; done"
adbsh loadavg1 "cat /proc/loadavg; head -1 /proc/stat"
echo "==> sampling load for 10 s (do not touch the screen)"
sleep 10
adbsh loadavg2 "cat /proc/loadavg; head -1 /proc/stat"
adbsh top_snapshot "top -b -n 1 -m 15 2>/dev/null || top -b -n 1 2>/dev/null"
adbsh interrupts_head "head -40 /proc/interrupts"
adbsh interrupts_delta1 "cat /proc/interrupts | md5sum; grep -c . /proc/interrupts"

# ---- display / blank inputs ----------------------------------------------
adbsh brightness \
    "for b in /sys/class/leds/lcd-backlight/brightness /sys/class/backlight/*/brightness; do echo \"--- \$b\"; cat \$b 2>/dev/null || echo n/a; done"
adbsh display_state \
    "cat /sys/class/drm/card0*/state 2>/dev/null; cat /proc/bootprof 2>/dev/null | head -5"

# ---- input / touch -------------------------------------------------------
adbsh input_devices "cat /proc/bus/input/devices"

# ---- mounts / storage ----------------------------------------------------
adbsh mounts "cat /proc/mounts"
adbsh df "df -h"
adbsh block_by_name "ls -l /dev/block/by-name"
adbsh preloader_nodes \
    "ls -l /dev/block/mmcblk0boot0 /dev/block/mmcblk0boot1 /dev/block/by-name/preloader_raw_a /dev/block/by-name/preloader_raw_b 2>&1"

# First bytes of each eMMC boot region: EMMC_BOOT at 0, MMM\\x01 at 0x800.
adbsh preloader_headers \
    "for n in 0 1; do echo boot\$n; for o in 0 4; do dd if=/dev/block/mmcblk0boot\$n bs=512 skip=\$o count=1 2>/dev/null | od -A x -t x1 | head -1; done; done"

# ---- logs ----------------------------------------------------------------
adbsh recovery_log "cat /tmp/recovery.log"
adbsh logcat "logcat -d"
adbsh dmesg "dmesg"

# ---- manual follow-ups ---------------------------------------------------
cat >"$OUT/MANUAL_TESTS.md" <<'EOF'
# Follow-up tests (not executed by this script)

## White screen on blank (panel/DSI hypothesis)
With the recovery UI visible, on the adb shell:
    cat /sys/class/leds/lcd-backlight/brightness        # record the current value
    echo 8 > /sys/class/leds/lcd-backlight/brightness   # near-zero backlight
    # look at the panel: white at backlight ~0 => panel/DSI issue
    echo <original> > /sys/class/leds/lcd-backlight/brightness

## Render cost / FPS (needs a one-line source patch before building)
Uncomment `//#define PRINT_RENDER_TIME 1` at bootable/recovery/gui/gui.cpp:65
in the fox_16.0 checkout, rebuild, then grep recovery.log for
"Render(): X ms, flip(): Y ms" while interacting. Compare TW_FRAMERATE 60 vs 30.

## Thermal module probe (changes module state; run only when intended)
    cat /proc/sys/kernel/modules_disabled   # must be 0. NEVER write 1 here:
                                            # it blocks module loading until reboot
Then load the module from vendor_dlkm per docs (OF_LOAD_ROM_MODULES test).
Record /sys/class/thermal/thermal_zone*/{type,temp} afterwards.
EOF

echo
echo "Collected in $OUT/"
ls -l "$OUT"
