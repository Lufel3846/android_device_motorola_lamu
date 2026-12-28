#!/usr/bin/env bash
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Local workaround for vendor/recovery main (fox_16.0).
#
# The bundled tools/magiskboot returns exit code 3 after a successful
# `unpack -n` of a vendor_boot image that carries a VBMETA section. OrangeFox's
# process_reference_vendor_boot_image() treats any non-zero exit as failure and
# returns early, so the stock platform fragment is never grafted and the built
# image keeps its minimal platform ramdisk.
#
# Patch the two unpack checks to accept 0 or 3 while still rejecting real
# failures. This is build-workspace only; re-run after `repo sync`.
#
# Usage: tools/patch_orangefox_reference.sh [build_top]
#
set -euo pipefail

TOP="${1:-$(pwd)}"
F="$TOP/vendor/recovery/OrangeFox_vendor.sh"

if [ ! -f "$F" ]; then
    echo "E: $F not found" >&2
    exit 1
fi

python3 - "$F" <<'PY'
import re
import sys

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    text = f.read()

if "mb_rc" in text:
    print("already patched: " + path)
    sys.exit(0)

# Match:
#   $FOX_VENDOR_PATH/tools/magiskboot unpack -n "$VAR"; [optional comment]
#   <indent>if [ "$?" != "0" ]; then
pattern = re.compile(
    r'(\$FOX_VENDOR_PATH/tools/magiskboot unpack -n "\$(?:image|FOX_REFERENCE_VENDOR_BOOT_IMAGE)"[^\n]*\n)'
    r'(\s*)if \[ "\$\?" != "0" \]; then'
)

def repl(match):
    command_line = match.group(1)
    indent = match.group(2)
    return (
        command_line
        + indent + "local mb_rc=$?;\n"
        + indent + 'if [ "$mb_rc" != "0" ] && [ "$mb_rc" != "3" ]; then'
    )

text, count = pattern.subn(repl, text)
if count != 2:
    print("E: expected 2 unpack blocks, found %d" % count, file=sys.stderr)
    sys.exit(1)

with open(path, "w", encoding="utf-8") as f:
    f.write(text)

print("patched " + path + " (%d blocks)" % count)
PY

grep -n 'mb_rc' "$F"