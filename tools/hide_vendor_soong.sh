#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Recovery-only build preparation.
#
# TheMuppets vendor trees ship generated Android.bp files whose
# soong_namespace imports reference full-ROM trees (device/motorola/mt6768-common,
# hardware/mediatek, ...) that are intentionally not present in this
# recovery-only tree. Soong parses every Android.bp in the source root and
# fails on the missing namespaces before the recovery build starts.
#
# The recovery does not use any Soong module from those vendor trees (it only
# copies firmware files), so renaming the two Android.bp files is the minimal
# fix. This is a build-workspace only change; the original repositories are
# untouched. Re-run this script after every `repo sync`.
#
# Usage: tools/hide_vendor_soong.sh [build_top]
#
set -euo pipefail

TOP="${1:-$(pwd)}"
cd "$TOP"

found=0
for rel in \
    vendor/motorola/lamu/Android.bp \
    vendor/motorola/mt6768-common/Android.bp; do
    if [ -f "$rel" ]; then
        mv "$rel" "$rel.disabled"
        echo "hid $rel"
        found=1
    elif [ -f "$rel.disabled" ]; then
        echo "already hidden $rel"
        found=1
    else
        echo "W: $rel not found (vendor tree not synced?)"
    fi
done

if [ "$found" = 0 ]; then
    echo "W: no vendor Android.bp files found; nothing to do"
fi