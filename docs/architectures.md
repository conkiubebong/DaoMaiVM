# Guest architecture profiles

The Manager exposes x86/x86_64, ARMv6/ARMv7/ARM64 (v8), RISC-V32/RISC-V64,
and experimental MIPS/PPC64/SPARC64 architecture choices:

The profile boundary also accepts common aliases (`x64`, `amd64`, `arm64`,
`armv8`, `armv8-a`, `arm64-v8`, `armv7-a`, and `arm64-v7`) and stores them as
the canonical backend names (`x86_64`, `aarch64`, or `armv7`).

Guest operating system is stored separately from architecture (`linux`,
`android`, `windows`, or `macos`), so an ARM64 Android profile and an x86_64
Windows profile remain distinct even when they use the same workspace UI.

| Guest | Backend executable family | Machine model | Intended use |
|---|---|---|---|
| x86_64 | compatibility backend | `q35` | Linux, Windows, Android-x86 ISO/IMG |
| aarch64 | compatibility backend | `virt` | ARM64 Linux/Android images |
| armv7 | compatibility backend | `virt` | ARMv7 Android images |
| armv6 | compatibility backend | `virt` | small ARM board/firmware experiments |
| x86 | compatibility backend | `q35` | 32-bit guest experiments |
| riscv32 | compatibility backend | `virt` | 32-bit RISC-V firmware |
| riscv64 | compatibility backend | `virt` | RISC-V Linux and firmware experiments |
| mips/mips64 | compatibility backend | board profile | experimental MIPS firmware |
| ppc64/sparc64 | compatibility backend | board profile | experimental firmware |

## Shared system image and per-VM data

An Android profile is intended to point `system_image_path` at one read-only
system image and give every VM a different `data_path` and `data_size_mb`. The
current storage tests verify the shared-path/per-VM-data contract, but do not
enforce host filesystem ACLs or hash the system image before and after a real
boot; see `docs/storage-audit.md`. The Manager creates
the data disk on first start and the context menu can clone a VM while retaining
the shared system image. The clone operation duplicates only the private data
disk, keeping large immutable images out of per-VM copies. A clone can request
a new virtual data capacity; the source remains unchanged and the target is
resized after the copy. The lightweight overlay action uses a differencing
image when the optional image utility is available; otherwise the safe full
copy remains the fallback. Overlay creation uses a relative backing name when
both files share a directory, preventing broken duplicated paths.
Existing raw disks can be resized directly, while COW disks can only be grown
through the typed image adapter; shrinking is rejected.

The Windows importer classifies `system.img` with bounded reads: Android
sparse magic, raw ext4 magic, or unknown raw. It never loads a multi-gigabyte
system image just to identify its format. A raw system partition still needs a
matching boot kernel/vendor ramdisk/DTB profile before it can boot.

The UI resolves the executable from the selected architecture at Start time;
it does not reuse the x86 binary for an ARM/RISC-V profile. Backend resolution
still reports whether acceleration is available or whether software emulation is being used.
Board-specific Android and Apple Virtualization profiles remain
separate capabilities because they need different firmware/device contracts.

For Android firmware archives, the Windows Manager can unpack a selected LZ4
boot member and split an Android boot v3/v4 container into a kernel and
ramdisk before launch. A standalone `system.img` is still only a system
partition; it does not imply that a device-specific kernel, vendor ramdisk,
DTB or verified-boot metadata is available.

The supplied Samsung `vendor_boot.img.lz4` also decompresses successfully. The
Windows firmware module validates the Android vendor-boot v3 header, extracts
the vendor ramdisk and DTB with bounded reads, and keeps those artifacts
separate until a device profile explicitly selects how they should be used.
The Manager can select the matching generic `boot.img` after `vendor_boot`; it
then creates a bounded merged ramdisk in vendor-first/generic-last order and
records the vendor ramdisk and DTB in the profile. DaoMaiVM still does not
silently attach a vendor ramdisk to an unrelated generic profile.

When `firmware_path` is set on a Linux/Android profile without an ISO, the
compatibility launch plan emits `-kernel`; `initrd_path` is emitted as
`-initrd`. Other guests retain the firmware-as-BIOS behavior.
