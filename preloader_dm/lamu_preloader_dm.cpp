/*
 * SPDX-FileCopyrightText: 2024 The LineageOS Project
 * SPDX-FileCopyrightText: 2026 The OrangeFox lamu device tree contributors
 * SPDX-License-Identifier: Apache-2.0
 *
 * Exposes preloader_raw_a/b to update_engine_sideload.
 * eMMC-only adaptation of hardware/mediatek/create_pl_dev (LineageOS).
 *
 * An eMMC boot region starts with a 0x800-byte MediaTek boot header
 * ("EMMC_BOOT"); the preloader_raw OTA image belongs AFTER it. A device node
 * starting at sector 0 would let an OTA overwrite that header. If the header is
 * not the expected one, no node is created, so the OTA fails before writing.
 */

#include <android-base/file.h>
#include <android-base/logging.h>
#include <android-base/unique_fd.h>
#include <fcntl.h>
#include <libdm/dm.h>
#include <linux/fs.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include <chrono>
#include <memory>
#include <string>

using android::base::unique_fd;
using android::dm::DeviceMapper;
using android::dm::DmTable;
using android::dm::DmTargetLinear;

namespace {

constexpr uint64_t kSectorSize = 512;
constexpr uint64_t kHeaderSize = 0x800;
constexpr char kEmmcMagic[] = "EMMC_BOOT";  // compared with its NUL

bool Expose(const std::string& name, const std::string& dev) {
    unique_fd fd(TEMP_FAILURE_RETRY(open(dev.c_str(), O_RDONLY | O_CLOEXEC)));
    if (fd == -1) {
        PLOG(ERROR) << "Cannot open " << dev;
        return false;
    }

    char magic[sizeof(kEmmcMagic)];
    if (!android::base::ReadFully(fd.get(), magic, sizeof(magic))) {
        PLOG(ERROR) << "Cannot read " << dev;
        return false;
    }
    if (memcmp(magic, kEmmcMagic, sizeof(kEmmcMagic)) != 0) {
        LOG(ERROR) << dev << " has no EMMC_BOOT header; NOT exposing " << name;
        return false;
    }

    uint64_t size = 0;
    if (ioctl(fd.get(), BLKGETSIZE64, &size) == -1 || size <= kHeaderSize) {
        PLOG(ERROR) << "Bad size for " << dev;
        return false;
    }

    const uint64_t start = kHeaderSize / kSectorSize;
    DmTable table;
    if (!table.AddTarget(std::make_unique<DmTargetLinear>(0, size / kSectorSize - start, dev,
                                                          start))) {
        LOG(ERROR) << "Cannot build the table for " << name;
        return false;
    }

    std::string path;
    if (!DeviceMapper::Instance().CreateDevice(name, table, &path, std::chrono::seconds(2))) {
        LOG(ERROR) << "Cannot create " << name;
        return false;
    }

    const std::string link = "/dev/block/by-name/" + name;
    if (symlink(path.c_str(), link.c_str()) == -1) {
        PLOG(ERROR) << "Cannot create " << link;
        return false;
    }
    LOG(INFO) << link << " -> " << path << " (" << dev << " + 0x800)";
    return true;
}

}  // namespace

int main(int, char** argv) {
    android::base::InitLogging(argv, &android::base::KernelLogger);
    const bool a = Expose("preloader_raw_a", "/dev/block/mmcblk0boot0");
    const bool b = Expose("preloader_raw_b", "/dev/block/mmcblk0boot1");
    return a && b ? 0 : 1;
}
