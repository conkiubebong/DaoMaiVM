# Android image layout for DaoMaiVM

DaoMaiVM can ship its runtime, image tools, boot extraction code and a small
set of known-good generic boot bundles inside the application directory. Large
`system.img` files remain external and are referenced by each VM profile. This
keeps the application small and lets multiple VMs share one read-only system
image while owning different data disks.

## What Treble does and does not make universal

Android Treble separates the framework/system side from the device/vendor
side. It does not make one kernel, vendor ramdisk, HAL set, DTB or AVB key valid
for every device. A boot bundle is reusable only when its architecture, virtual
board, kernel ABI, vendor interface and verified-boot configuration match.

The practical DaoMaiVM rule is:

| Component | Can be shared? | Profile ownership |
|---|---:|---|
| DaoMaiVM executable and image tools | yes | application installation |
| Generic AOSP system image | often, within one API/architecture family | external read-only path |
| Kernel/GKI | only for a compatible virtual board and ABI | boot bundle |
| Generic ramdisk | often with the matching GKI | boot bundle |
| `vendor_boot` ramdisk | no, unless the vendor interface matches | device/board bundle |
| DTB/DTBO | no, unless the virtual board matches | device/board bundle |
| `vendor`, `product`, `system_ext` | no general universal guarantee | image set or external paths |
| `metadata.img` | writable Android filesystem state, never shared while running | optional per-image/profile path |
| `data.img` | never shared between running VMs | per-VM storage path |

## Recommended directories

```text
DaoMaiVM/
  runtime/                 # small tools and verified generic boot bundles
    android/
      aarch64-generic/
        kernel/Image
        ramdisk.img
        dtb/                 # only when required by that virtual board
      x86_64-generic/
        kernel/bzImage
        ramdisk.img
  images/                  # optional user-managed external images
  work/data/<vm-id>.img    # private data, never shared
```

The profile keeps `system_image_path` outside this tree when desired, while
`firmware_path`, `initrd_path`, `vendor_ramdisk_path` and `dtb_path` identify the
matching boot bundle. DaoMaiVM must refuse or clearly mark a profile as
`needs boot files` when only a system partition is present.

## Samsung/physical-device images

A phone firmware `system.img` is not automatically a generic virtual-machine
system. It usually depends on matching `vendor`, `product`, `vendor_boot`, DTB,
kernel drivers and device-specific AVB metadata. DaoMaiVM can import and share
the file safely, but booting it requires a matching virtual hardware contract;
Treble alone is not sufficient.

## Current implementation contract

The Windows UI classifies a selected `system.img`, looks beside it for
`boot.img` or `boot.img.lz4`, and extracts the boot container through bounded
code when found. A sparse image is converted to
`work/android/system-vm-N.raw.img` through the streaming sparse converter; it
is never sent directly to the raw-disk launch path. A raw-ext4 image without a
matching kernel/boot bundle remains non-startable. Once the boot contract is
complete, the UI creates a separate data path for the VM. The profile model
carries the system, kernel, initrd, vendor ramdisk and DTB paths independently,
so adding another compatible boot bundle does not require copying the system
image into the project.

When a compatible Android bundle provides `metadata.img` beside `system.img`,
the Windows importer detects and persists it independently. It is writable and
is never treated as a shared read-only system or vendor image; cloned profiles
retain the reference while their private data disk remains separate.

DaoMaiVM now installs `tigr_android_lpd` and uses its bounded metadata reader
for the preflight path. A dynamic-partition `system.img` is kept external and
read-only; the reader inspects only the liblp metadata range and reports the
logical partitions before launch. The guest still performs the authoritative
device-mapper mapping, so the host never copies the multi-gigabyte super image.

For Samsung firmware delivered as an AP `.tar`, DaoMaiVM also has a bounded
member extractor for exactly `boot.img.lz4` and `vendor_boot.img.lz4`. It scans
512-byte tar headers and copies only those members in 64 KiB ranges; it never
extracts the full AP archive or the large system partition. The current
SM-G990E AP archive was verified to contain both members. The generic
`tigr_tar` package was audited first, but its file-backed Win32 layer conflicts
with the existing `tigr_fs` FFI, so the desktop boundary uses the smaller
adapter in `control/android_ap_tar_windows.tg`.

## ARM software-emulation probe

The external API 34 ARM64 image was also boot-probed with the compatibility
backend on an x86_64 Windows host. The Android 14 kernel reached `/init`, loaded
the virtio block modules, created all dynamic partitions and started Android
userspace services when matching `vendor.img`, a GPT-labelled metadata image
and a private ext4 data image were attached. The remaining failure is the
Android guest's `fstab.ranchu` device contract: it expects `/data` on the
whole `vdc` device and metadata through the
`a003c00.virtio_mmio/by-name/metadata` path. The generic launch plan currently
attaches the images but does not yet select that exact bus/order contract, so
this is not promoted to a complete Android boot or MCP `running` result.
