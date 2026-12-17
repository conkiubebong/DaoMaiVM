fn main() {
    println!("cargo:rerun-if-changed=src/vz_restore.m");
    if std::env::var_os("CARGO_CFG_TARGET_OS").as_deref() == Some(std::ffi::OsStr::new("macos")) {
        cc::Build::new()
            .file("src/vz_restore.m")
            .flag("-fobjc-arc")
            .flag("-fmodules")
            .compile("daomaivm_vz_restore");
        println!("cargo:rustc-link-framework=Foundation");
        println!("cargo:rustc-link-framework=Virtualization");
    }
}
