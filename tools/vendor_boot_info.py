#!/usr/bin/env python3
#
# SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
# SPDX-License-Identifier: Apache-2.0
#
# Parse and validate an Android vendor_boot image (header v3/v4).
# No external dependencies; this tool does not decompress ramdisk fragments.

import argparse
import hashlib
import json
import os
import struct
import sys

PAGE = 0x1000


def align(value, page):
    return (value + page - 1) // page * page


def main():
    parser = argparse.ArgumentParser(description="Inspect an Android vendor_boot image")
    parser.add_argument("--image", required=True, help="path to vendor_boot.img")
    parser.add_argument("--dump-dtb", help="write the DTB section to this path")
    parser.add_argument("--dump-vendor-ramdisk", help="write the raw vendor ramdisk section")
    parser.add_argument("--expect-header", type=int, default=None, help="exit 1 unless header version matches")
    parser.add_argument("--json", action="store_true", help="print JSON instead of text")
    args = parser.parse_args()

    with open(args.image, "rb") as f:
        data = f.read()

    if len(data) < 2128 or data[:8] != b"VNDRBOOT":
        print("ERROR: not a VNDRBOOT image", file=sys.stderr)
        return 1

    version, page_size, kernel_addr, ramdisk_addr, ramdisk_size = struct.unpack_from("<IIIII", data, 8)
    cmdline = data[28:28 + 2048].split(b"\0", 1)[0].decode("utf-8", "replace")
    tags_addr = struct.unpack_from("<I", data, 2076)[0]
    name = data[2080:2096].split(b"\0", 1)[0].decode("utf-8", "replace")
    header_size, dtb_size = struct.unpack_from("<II", data, 2096)
    dtb_addr = struct.unpack_from("<Q", data, 2104)[0]
    table_size, table_num, table_entry_size, bootconfig_size = struct.unpack_from("<IIII", data, 2112)

    if page_size == 0:
        print("ERROR: invalid page size 0", file=sys.stderr)
        return 1

    if args.expect_header is not None and version != args.expect_header:
        print(f"ERROR: header version {version}, expected {args.expect_header}", file=sys.stderr)
        return 1

    ramdisk_offset = align(header_size, page_size)
    dtb_offset = ramdisk_offset + align(ramdisk_size, page_size)
    table_offset = dtb_offset + align(dtb_size, page_size)
    bootconfig_offset = table_offset + align(table_size, page_size)

    if table_offset + table_size > len(data):
        print("ERROR: vendor ramdisk table exceeds file size", file=sys.stderr)
        return 1

    fragments = []
    for index in range(table_num):
        entry = data[table_offset + index * table_entry_size:
                     table_offset + (index + 1) * table_entry_size]
        if len(entry) < 44:
            print(f"ERROR: truncated fragment table entry {index}", file=sys.stderr)
            return 1
        frag_size, frag_offset, frag_type = struct.unpack_from("<III", entry, 0)
        frag_name = entry[12:44].split(b"\0", 1)[0].decode("utf-8", "replace")
        board_ids = struct.unpack_from("<16I", entry, 44)
        fragments.append({
            "index": index,
            "size": frag_size,
            "offset": frag_offset,
            "type": frag_type,
            "type_name": {1: "PLATFORM", 2: "RECOVERY", 3: "DLKM"}.get(frag_type, "UNKNOWN"),
            "name": frag_name,
            "board_id": [x for x in board_ids if x],
        })

    dtb = data[dtb_offset:dtb_offset + dtb_size]
    info = {
        "file": os.path.abspath(args.image),
        "file_size": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
        "magic": data[:8].decode("ascii", "replace"),
        "header_version": version,
        "page_size": page_size,
        "kernel_addr": kernel_addr,
        "ramdisk_addr": ramdisk_addr,
        "tags_addr": tags_addr,
        "dtb_addr": dtb_addr,
        "vendor_ramdisk_size": ramdisk_size,
        "vendor_ramdisk_offset": ramdisk_offset,
        "dtb_size": dtb_size,
        "dtb_offset": dtb_offset,
        "dtb_sha256": hashlib.sha256(dtb).hexdigest(),
        "table_offset": table_offset,
        "table_size": table_size,
        "table_num": table_num,
        "table_entry_size": table_entry_size,
        "bootconfig_offset": bootconfig_offset,
        "bootconfig_size": bootconfig_size,
        "cmdline": cmdline,
        "name": name,
        "fragments": fragments,
    }

    if args.dump_dtb:
        with open(args.dump_dtb, "wb") as f:
            f.write(dtb)
        info["dtb_dumped_to"] = os.path.abspath(args.dump_dtb)

    if args.dump_vendor_ramdisk:
        with open(args.dump_vendor_ramdisk, "wb") as f:
            f.write(data[ramdisk_offset:ramdisk_offset + ramdisk_size])
        info["vendor_ramdisk_dumped_to"] = os.path.abspath(args.dump_vendor_ramdisk)

    if args.json:
        print(json.dumps(info, indent=2))
    else:
        for key in (
            "file", "file_size", "sha256", "header_version", "page_size",
            "kernel_addr", "ramdisk_addr", "tags_addr", "dtb_addr",
            "vendor_ramdisk_size", "dtb_size", "dtb_sha256",
            "table_size", "table_num", "table_entry_size",
            "bootconfig_size", "cmdline",
        ):
            value = info[key]
            if isinstance(value, int) and key.endswith("_addr"):
                value = hex(value)
            print(f"{key}: {value}")
        print("fragments:")
        for frag in fragments:
            print(
                f"  [{frag['index']}] type={frag['type']} ({frag['type_name']}) "
                f"name={frag['name']!r} size={frag['size']} offset={frag['offset']}"
            )

    return 0


if __name__ == "__main__":
    sys.exit(main())