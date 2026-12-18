# Android sparse stream helper

This small Rust helper converts an Android sparse image to a raw image with a
fixed 1 MiB buffer. It is intended for multi-gigabyte external images such as
Samsung `super.img.lz4` after decompression; the source and target remain
outside the application bundle.

Build and test on Linux/WSL:

```sh
cargo test --manifest-path native/android-sparse-stream/Cargo.toml --offline
cargo build --manifest-path native/android-sparse-stream/Cargo.toml \
  --target x86_64-pc-windows-gnu --release --offline
```

The helper refuses to overwrite an existing target, limits logical output to
16 GiB, removes an incomplete target after an error, and supports raw, fill,
don't-care and CRC sparse chunks. The existing bounded `tigr_android_lpd`
preflight remains the authority for the UI metadata report. It also supports
streaming extraction from a
raw Android `super` image without mounting it:

```text
daomaivm-android-sparse-stream.exe extract super.raw.img vendor vendor.raw.img
```

The `extract` subcommand reads liblp geometry/tables, accepts only a validated
partition name, supports linear and zero extents, and keeps the same 16 GiB
output limit and fixed buffer. It is suitable for Samsung AP images where
`vendor` and `product` are logical partitions inside `super`, not standalone
files.

The Tigr worker remains available for small compatibility tests, but it is not
safe for multi-gigabyte sparse conversion: a real 11.43 GiB conversion grew
its private memory to about 5.48 GiB. The Rust helper completed the same
conversion with about 2.9 MiB RSS. This is why large-image conversion must use
the native helper before it is exposed as a general UI action.
