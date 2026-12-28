#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# READ-ONLY check of the eMMC boot regions (preloader). Never writes to the
# device. Copies both regions to the PC (a backup) and checks their headers.
#
# Works in recovery (adbd is root) or in a rooted ROM (through su).
# Usage: tools/check_preloader.sh [OUTPUT_DIR]
#        tools/check_preloader.sh --files BOOT0.img BOOT1.img
#
# Runs on Linux and macOS (BSD userland, bash 3.2).
set -u

command -v timeout >/dev/null 2>&1 || timeout() { shift; "$@"; }
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }
filesize() { wc -c <"$1" | tr -d ' '; }

hexat() { dd if="$1" bs=1 skip="$2" count="$3" 2>/dev/null | od -An -v -tx1 | tr -d ' \n'; }

classify() {
    local at0 at800
    at0="$(hexat "$1" 0 10)"
    at800="$(hexat "$1" 2048 4)"
    if [ "$at0" = "454d4d435f424f4f5400" ] && [ "$at800" = "4d4d4d01" ]; then
        echo OK
    elif [ "${at0:0:8}" = "4d4d4d01" ]; then
        echo OVERWRITTEN
    else
        echo "UNKNOWN(at0=$at0 at800=$at800)"
    fi
}

if [ "${1:-}" = "--files" ]; then
    [ $# -eq 3 ] || { echo "usage: $0 --files BOOT0 BOOT1" >&2; exit 2; }
    files=("$2" "$3")
else
    OUT="${1:-lamu-preloader-$(date +%Y%m%d-%H%M%S)}"
    mkdir -p "$OUT" || exit 2
    if [ "$(timeout 10 adb shell id -u 2>/dev/null | tr -d '\r')" = 0 ]; then
        rd() { timeout 60 adb exec-out "cat $1"; }
        rt() { timeout 10 adb shell "$1"; }
    elif [ "$(timeout 20 adb shell "su -c 'id -u'" 2>/dev/null | tr -d '\r')" = 0 ]; then
        rd() { timeout 60 adb exec-out "su -c 'cat $1'"; }
        rt() { timeout 10 adb shell "su -c '$1'"; }
    else
        echo "E: no root over adb. If the recovery is still starting, wait for its" >&2
        echo "   menu and run this again. In a ROM, allow su for the shell." >&2
        exit 2
    fi
    files=()
    for n in 0 1; do
        f="$OUT/mmcblk0boot$n.img"
        rd "/dev/block/mmcblk0boot$n" >"$f"
        want="$(rt "cat /sys/block/mmcblk0boot$n/size" | tr -d '\r')"
        if [ -z "$want" ] || [ "$(filesize "$f")" != "$((want * 512))" ]; then
            echo "E: incomplete read of mmcblk0boot$n: got $(filesize "$f") bytes, expected ${want:-?} sectors" >&2
            exit 2
        fi
        files+=("$f")
    done
    echo "active slot: $(rt 'getprop ro.boot.slot_suffix' | tr -d '\r')"
    (cd "$OUT" && sha256 mmcblk0boot*.img | tee SHA256SUMS)
fi

rc=0
for n in 0 1; do
    state="$(classify "${files[$n]}")"
    echo "mmcblk0boot$n: $state"
    [ "$state" = OK ] || rc=1
done
if [ "$rc" = 0 ]; then
    echo "Both boot regions have a valid header."
else
    echo "WARNING: do NOT switch slot, sideload or install an OTA until this is repaired."
fi
exit "$rc"
