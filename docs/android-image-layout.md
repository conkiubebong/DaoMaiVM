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

The verified SM-G990E AP archive supplied for local testing follows this
layout: it contains `boot.img.lz4`, `vendor_boot.img.lz4`, and a compressed
`super.img.lz4` of approximately 3.72 GB; it does not contain a standalone
`system.img`. The AP importer extracts only the two bounded boot artifacts.
It deliberately does not silently expand `super.img.lz4` into another
multi-gigabyte copy. The resulting profile must therefore reference an
externally prepared raw/sparse `super` or `system` image, or use a future
streaming storage-import operation with an explicit destination and progress
report. A boot artifact extraction success is not evidence that the Samsung
framework image is directly runnable.

## Current implementation contract

### Debug system overlay contract

The Windows debug worker can create a sparse qcow2 runtime layer whose raw
backing is the external `system_image_path`. The backing path is never replaced
or opened as a writable launch disk. The profile stores the generated layer in
`system_overlay_path`; Android `virt` launch uses that layer without
`readonly=on`, while the original system path remains the durable source.

This is a storage/debug contract only. The worker does not patch Android init,
does not add a boot-control HAL, and never reports `sys.boot_completed` or
full-framework boot. The layer may be released only after the VM is stopped;
the release operation deletes only the generated overlay. If the image tool is
unavailable, the worker returns an error and does not silently fall back to a
full copy.

The ARM64 API 34 probe confirms why this distinction matters. The original
image reaches first-stage mounts, logical partitions, APEX activation and
`zygote-start`, then `update_verifier` reboots because
`android.hardware.boot.IBootControl/default` is unavailable. A temporary
offline copy with only that init action removed reaches the `zygote` service,
but the process still restarts and the guest never reports
`sys.boot_completed`; `qemu-props` also exits because the upstream generic
board does not provide the emulator's goldfish pipe. The temporary experiment
is retained only as a diagnostic log, not as a shipped image mutation.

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

The external API 34 ARM64 image was boot-probed with the compatibility backend
on an x86_64 Windows host. The Android 14 kernel reaches `/init`, loads the
virtio block modules, creates all dynamic partitions and activates APEX when
matching `vendor.img`, a GPT-labelled metadata image and a private ext4 data
image are attached. The launch plan now uses the verified device order:
system `virtio-mmio-bus.27`, vendor `.28`, data `.29`, metadata `.30`, with
`androidboot.boot_devices=a003600.virtio_mmio`; the guest's
`fstab.ranchu` `/data` and metadata paths are consequently resolved. This is
first-stage/userspace preparation evidence, not a complete Android framework
boot or MCP `running` result until the emulator-specific boot-control,
property-pipe and zygote contracts are supplied.

## Android host-backend inventory (2026-12-18)

The local source audit pinned the Android host-backend fork at
`work/research/aosp-external-qemu` commit `64c344e`. Its ARM board sources
provide the `linux,ranchu` device tree identity, battery device and address
constants for display, pipe, input, audio and sync. The checkout does not
contain the host pipe implementation or the complete display/plugin payload;
its build files reference external Android plugin packages that are not part
of this repository.

This means the current ARM64 generic launch can prove kernel/init/first-stage
and logical-partition progress, but it cannot make `qemu-props`, SurfaceFlinger
or the Android framework work merely by changing host argv. The missing pieces
are coupled guest/host contracts:

1. guest `android.hardware.boot.IBootControl/default`, its init service and
   VINTF declaration;
2. a compatible property-pipe transport, guest driver/library and permissions;
3. the matching graphics HAL stack and host display transport;
4. a launcher that verifies serial markers, ADB transport and
   `sys.boot_completed=1` before claiming framework readiness.

The guest BootControl and graphics sources belong to the Android image build,
not to a storage overlay. DaoMaiVM therefore keeps the external `system.img`
immutable and exposes the missing capabilities through preflight/readiness
status. Any future host backend should remain an optional process/package with
its source and license notices preserved; it must not be copied into the core
VM manager or presented as a universal Treble runtime.

The pure parser in `control/android_readiness.tg` is the shared evidence
contract for the next probe integration. It accepts bounded serial text,
`sys.boot_completed` output and a boot generation, and can only produce
`control_only`, `first_stage_only` or `framework_ready` from explicit evidence.
The BootControl failure path is classified as `first_stage_only` plus
`framework=failed`; it never upgrades a QMP/control-only process or a stale
ADB `sys.boot_completed=1` value to a guest framework claim in that boot
generation. `tests/test_android_readiness.tg` covers stopped/no-evidence,
first-stage, BootControl failure, stale-ADB rejection, ADB framework-ready and
generation guards.

The exact ARM64 BootControl port decision and pinned Apache-2.0 upstream
revisions are recorded in [android-arm64-bootcontrol-port.md](android-arm64-bootcontrol-port.md).

The supplied SM-G990E boot kernel was also probed with the extracted vendor
ramdisk and super image. The compatibility board produced no PL011 serial
output, even when the phone DTB was omitted; the probe records this as
`no_serial_board_mismatch`. The phone kernel/DTB/UART contract must therefore
be ported as a matching board backend before this image can be called
bootable on the generic ARM64 machine.
