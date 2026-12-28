#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Applies every build-workspace workaround. Run once after each `repo sync`.
# Usage: tools/prepare_build.sh [build_top]
#
set -euo pipefail

TOP="$(cd "${1:-$PWD}" && pwd)"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$TOP/build/envsetup.sh" ] || { echo "E: $TOP is not the build top" >&2; exit 1; }

"$HERE/hide_vendor_soong.sh" "$TOP"
"$HERE/patch_recovery_rsync.sh" "$TOP"
"$HERE/patch_orangefox_reference.sh" "$TOP"

FW="$TOP/vendor/motorola/mt6768-common/proprietary/recovery/root/vendor/firmware"
[ -f "$FW/chipone_firmware.bin" ] || echo "W: chipone firmware missing: touch will not work"
[ -f "$HERE/../stock/vendor_boot.img" ] || echo "W: stock/vendor_boot.img missing: the image will NOT be bootable"
echo "I: build workspace ready"
