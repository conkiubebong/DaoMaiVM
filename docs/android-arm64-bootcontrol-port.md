# Android ARM64 BootControl port decision

## Verified blocker

The generic Android 14 ARM64 vendor image currently used for the direct
backend has no `android.hardware.boot-service*` binary, init `.rc`, or VINTF
entry for `android.hardware.boot.IBootControl/default`. The serial evidence is:

```text
Could not find android.hardware.boot.IBootControl/default
update_verifier: Error getting bootctrl module
reboot
```

The image also has no `misc` partition and no `ro.boot.slot_suffix`. Therefore
copying the stock AOSP HAL into the existing vendor image would not be a valid
fix; it expects board-specific slot metadata and policy.

## Pinned upstream sources

The next image-build wave must use matching Android 14 sources, not a binary
copied from another board:

| Component | Revision | License | Role |
|---|---|---|---|
| `hardware/interfaces/boot/aidl` | `android-14.0.0_r71`, `5ecadeb354186260fbf2cb223eb712c79b640119` | Apache-2.0 | `IBootControl`, service and VINTF contract |
| `system/sepolicy` | `android-14.0.0_r71`, `5e74aa10bef5df5451c9dfdf3fb93d13d58f0de5` | Apache-2.0 | HAL domain, contexts and permissions |
| Goldfish board sources | `689f2e61d795ba3ce93eada665e9034f541db47d` | Apache-2.0/NOTICE | Ranchu-compatible board reference |
| `update_verifier` | `5880e9e924fbae9e1b55ff8747537ebb64323d87` | Apache-2.0 | Consumer that exposes the missing service failure |

## Recommended profile contract

The source audit is now reproducible in the ignored research checkout
`work/research/aosp-hardware-interfaces` at commit
`5ecadeb354186260fbf2cb223eb712c79b640119`. Its `default/Android.bp` and
`BootControl.h` confirm that the stock service is not an NDK-only drop-in: it
links generated AIDL `BnBootControl`, `libboot_control`, `libbinder_ndk`,
`libbase` and `liblog`, and is packaged with an APEX/vendor init service. The
current SDK/NDK installation has AIDL headers/tools but no matching
`libboot_control` or platform service build graph, so DaoMaiVM must not emit a
fake host-side replacement and call it a guest HAL.

For a DaoMaiVM emulator-only, single-slot profile, build a dedicated vendor
service with these explicit semantics:

- `getNumberSlots() = 1`, current/active slot `0`, suffix `""`;
- slot `0` is always bootable and successful;
- merge status is `NONE`; `markBootSuccessful()` succeeds;
- slot-changing and OTA operations return a deliberate unsupported result;
- package the service, init declaration and VINTF manifest together in the
  vendor image, with the normal `hal_bootctl_default` SELinux policy;
- do not disable SELinux and do not patch the immutable external `system.img`.

Expected vendor artifacts are:

```text
/vendor/bin/hw/android.hardware.boot-service.daomai
/vendor/etc/init/android.hardware.boot-service.daomai.rc
/vendor/etc/vintf/manifest/android.hardware.boot-service.daomai.xml
```

This service is not implemented in DaoMaiVM itself because its AIDL stubs,
SELinux policy, vendor image build and board ABI belong to the Android image
build. Until a matching vendor image is supplied, readiness must remain
`first_stage_only`/`framework=failed`; a host flag must never promote it to
`framework_ready`.

The BootControl service alone may not complete boot: the same image still
requires matching property-pipe, graphics and VINTF contracts. The existing
readiness parser therefore continues to require serial plus
`sys.boot_completed=1` evidence.

References: [AOSP `IBootControl`](https://android.googlesource.com/platform/hardware/interfaces/+/android-14.0.0_r71/boot/aidl/android/hardware/boot/IBootControl.aidl), [AOSP default HAL](https://android.googlesource.com/platform/hardware/interfaces/+/android-14.0.0_r71/boot/aidl/default/), [AIDL HAL requirements](https://source.android.com/docs/core/architecture/aidl/aidl-hals).
