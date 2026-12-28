#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
"""Append tokens to the cmdline field of a copy of a vendor_boot image.

The OrangeFox reference graft repacks the stock vendor_boot with magiskboot,
which preserves the stock image header (including its 2048-byte cmdline field)
and therefore ignores ``BOARD_KERNEL_CMDLINE``. This helper writes a copy of the
reference image with extra kernel cmdline tokens so recovery boots with the
intended parameters (for lamu: ``androidboot.selinux=permissive``, required by
the AIDL boot control HAL to access the misc partition).

vendor_boot header (v3/v4) layout:

    uint8  magic[8];             // offset 0
    uint32 header_version;       // offset 8
    uint32 page_size;            // offset 12
    uint32 kernel_addr;          // offset 16
    uint32 ramdisk_addr;         // offset 20
    uint32 vendor_ramdisk_size;  // offset 24
    uint8  cmdline[2048];        // offset 28
    ...

The original file is never modified.
"""

import shutil
import sys

CMD_LINE_OFFSET = 28
CMD_LINE_LENGTH = 2048
MAGIC = b"VNDRBOOT"


def main() -> int:
    if len(sys.argv) < 4:
        print(f"usage: {sys.argv[0]} <src> <dst> <token> [<token> ...]", file=sys.stderr)
        return 2

    src, dst, *tokens = sys.argv[1:]

    with open(src, "rb") as f:
        if f.read(len(MAGIC)) != MAGIC:
            print(f"error: {src} is not a vendor_boot image (bad magic)", file=sys.stderr)
            return 1

    shutil.copyfile(src, dst)

    with open(dst, "r+b") as f:
        f.seek(CMD_LINE_OFFSET)
        raw = f.read(CMD_LINE_LENGTH)
        current = raw.split(b"\x00", 1)[0].decode("utf-8", "replace")
        parts = current.split()
        for token in tokens:
            if token not in parts:
                parts.append(token)
        cmdline = " ".join(parts).encode("utf-8")
        if len(cmdline) >= CMD_LINE_LENGTH:
            print(f"error: cmdline too long ({len(cmdline)} >= {CMD_LINE_LENGTH})", file=sys.stderr)
            return 1
        f.seek(CMD_LINE_OFFSET)
        f.write(cmdline + b"\x00" * (CMD_LINE_LENGTH - len(cmdline)))

    print(f"patched cmdline -> {dst}: {current} | + {' '.join(tokens)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
