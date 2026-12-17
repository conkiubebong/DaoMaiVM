//! Bounded native-host bridge.
//!
//! The process deliberately has no shell execution and accepts only the small
//! operation vocabulary emitted by control/macos_native_bridge.tg. `probe` is
//! implemented first so packaging can test the host capability independently;
//! The `serve` mode keeps one process alive so the eventual Virtualization
//! framework object can have the same owner for start/status/stop. On hosts
//! other than macOS it remains a capability-safe protocol harness.

use std::env;
use std::io::{self, BufRead, Write};
use std::path::Path;

#[cfg(target_os = "macos")]
unsafe extern "C" {
    fn daomaivm_vz_restore_validate(
        restore_path: *const std::ffi::c_char,
        requested_cpus: u32,
        requested_memory: u64,
        error_buffer: *mut std::ffi::c_char,
        error_length: usize,
    ) -> i32;
    fn daomaivm_vz_restore_start(
        restore_path: *const std::ffi::c_char,
        data_path: *const std::ffi::c_char,
        auxiliary_path: *const std::ffi::c_char,
        requested_cpus: u32,
        requested_memory: u64,
        out_handle: *mut *mut std::ffi::c_void,
        error_buffer: *mut std::ffi::c_char,
        error_length: usize,
    ) -> i32;
    fn daomaivm_vz_stop(handle: *mut std::ffi::c_void, error_buffer: *mut std::ffi::c_char, error_length: usize) -> i32;
    fn daomaivm_vz_release(handle: *mut std::ffi::c_void);
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Operation {
    Probe,
    Start,
    Stop,
    Serve,
}

fn operation(value: &str) -> Result<Operation, String> {
    match value {
        "probe" => Ok(Operation::Probe),
        "start" => Ok(Operation::Start),
        "stop" => Ok(Operation::Stop),
        "serve" => Ok(Operation::Serve),
        _ => Err(format!("unsupported operation: {value}")),
    }
}

const MAX_SESSION_LINE: usize = 4096;

struct Session {
    state: &'static str,
    vm_id: String,
    #[cfg(target_os = "macos")]
    native_handle: Option<*mut std::ffi::c_void>,
}

impl Session {
    fn new() -> Self {
        Self {
            state: "stopped",
            vm_id: String::new(),
            #[cfg(target_os = "macos")]
            native_handle: None,
        }
    }
}

#[cfg(target_os = "macos")]
impl Drop for Session {
    fn drop(&mut self) {
        if let Some(handle) = self.native_handle.take() {
            let mut buffer = vec![0i8; 1024];
            unsafe {
                let _ = daomaivm_vz_stop(handle, buffer.as_mut_ptr(), buffer.len());
                daomaivm_vz_release(handle);
            }
        }
    }
}

fn json_escape(value: &str) -> String {
    value.replace('\\', "\\\\").replace('"', "\\\"")
}

fn session_line(session: &mut Session, line: &str) -> String {
    let line = line.trim();
    if line.is_empty() { return String::new(); }
    if line.len() > MAX_SESSION_LINE {
        return r#"{"ok":false,"error":"session command too long"}"#.to_string();
    }
    let mut fields = line.split_whitespace();
    let command = fields.next().unwrap_or("");
    match command {
        "status" => format!(
            r#"{{"ok":true,"state":"{}","id":"{}"}}"#,
            session.state, json_escape(&session.vm_id)),
        "shutdown" => r#"{"ok":true,"event":"shutdown"}"#.to_string(),
        "stop" => {
            #[cfg(target_os = "macos")]
            if let Some(handle) = session.native_handle.take() {
                let mut buffer = vec![0i8; 1024];
                let code = unsafe { daomaivm_vz_stop(handle, buffer.as_mut_ptr(), buffer.len()) };
                unsafe { daomaivm_vz_release(handle); }
                if code != 0 {
                    let message = unsafe { std::ffi::CStr::from_ptr(buffer.as_ptr()) }
                        .to_string_lossy();
                    session.state = "error";
                    return format!(r#"{{"ok":false,"error":"{}"}}"#, json_escape(&message));
                }
            }
            session.state = "stopped";
            r#"{"ok":true,"state":"stopped"}"#.to_string()
        }
        "start" => {
            let id = fields.next().unwrap_or("");
            let rest: Vec<&str> = fields.collect();
            if id.is_empty() || rest.is_empty() {
                return r#"{"ok":false,"error":"start requires id and arguments"}"#.to_string();
            }
            if rest.iter().any(|value| *value == "--guest") {
                #[cfg(target_os = "macos")]
                {
                    let value = |flag: &str| rest.iter().position(|item| *item == flag)
                        .and_then(|index| rest.get(index + 1)).copied();
                    if value("--guest") != Some("macos") {
                        return r#"{"ok":false,"error":"unsupported native guest"}"#.to_string();
                    }
                    let restore = match value("--restore") {
                        Some(path) => path,
                        None => return r#"{"ok":false,"error":"macOS start requires --restore"}"#.to_string(),
                    };
                    let data = match value("--data") {
                        Some(path) => path,
                        None => return r#"{"ok":false,"error":"macOS start requires --data"}"#.to_string(),
                    };
                    let cpus = value("--cpus").and_then(|item| item.parse::<u32>().ok()).unwrap_or(0);
                    let memory = value("--memory-mb").and_then(|item| item.parse::<u32>().ok()).unwrap_or(0);
                    match native_restore_start(restore, data, cpus, memory) {
                        Ok(handle) => {
                            session.native_handle = Some(handle);
                            session.vm_id = id.to_string();
                            session.state = "running";
                            return format!(r#"{{"ok":true,"state":"running","id":"{}"}}"#, json_escape(id));
                        }
                        Err(error) => return format!(r#"{{"ok":false,"error":"{}"}}"#, json_escape(&error)),
                    }
                }
                #[cfg(not(target_os = "macos"))]
                {
                    return r#"{"ok":false,"error":"native macOS lifecycle unavailable on this host"}"#.to_string();
                }
            }
            let _kernel = rest[0];
            if cfg!(not(target_os = "macos")) {
                return r#"{"ok":false,"error":"native macOS lifecycle unavailable on this host"}"#.to_string();
            }
            r#"{"ok":false,"error":"Virtualization.framework lifecycle is not connected in this build"}"#.to_string()
        }
        _ => r#"{"ok":false,"error":"unsupported session command"}"#.to_string(),
    }
}

#[cfg(target_os = "macos")]
fn native_restore_start(path: &str, data: &str, cpus: u32, memory_mb: u32) -> Result<*mut std::ffi::c_void, String> {
    use std::ffi::{CStr, CString};
    let restore = CString::new(path).map_err(|_| "restore path contains NUL".to_string())?;
    let data = CString::new(data).map_err(|_| "data path contains NUL".to_string())?;
    let auxiliary = CString::new(format!("{}.aux", data.to_string_lossy()))
        .map_err(|_| "auxiliary path contains NUL".to_string())?;
    let mut handle = std::ptr::null_mut();
    let mut buffer = vec![0i8; 1024];
    let code = unsafe {
        daomaivm_vz_restore_start(restore.as_ptr(), data.as_ptr(), auxiliary.as_ptr(), cpus,
                                   (memory_mb as u64).saturating_mul(1024 * 1024), &mut handle,
                                   buffer.as_mut_ptr(), buffer.len())
    };
    if code == 0 && !handle.is_null() { return Ok(handle); }
    let message = unsafe { CStr::from_ptr(buffer.as_ptr()) }.to_string_lossy().into_owned();
    Err(format!("native restore start failed ({code}): {message}"))
}

fn serve() -> Result<(), String> {
    let stdin = io::stdin();
    let mut stdout = io::BufWriter::new(io::stdout());
    let mut session = Session::new();
    for line in stdin.lock().lines() {
        let line = line.map_err(|error| format!("session input failed: {error}"))?;
        let response = session_line(&mut session, &line);
        if response.is_empty() { continue; }
        writeln!(stdout, "{response}").map_err(|error| format!("session output failed: {error}"))?;
        stdout.flush().map_err(|error| format!("session flush failed: {error}"))?;
        if line.trim() == "shutdown" { break; }
    }
    Ok(())
}

#[cfg(target_os = "macos")]
fn native_probe() -> Result<(), String> {
    use objc2_virtualization::VZVirtualMachine;

    // The framework also requires the virtualization entitlement for a valid
    // VM configuration; this probe intentionally reports availability only.
    if unsafe { VZVirtualMachine::isSupported() } {
        Ok(())
    } else {
        Err("native virtualization is unavailable on this host".to_string())
    }
}

#[cfg(target_os = "macos")]
fn native_restore_validate(path: &str, cpus: u32, memory_mb: u32) -> Result<(), String> {
    use std::ffi::{CStr, CString};
    let path = CString::new(path).map_err(|_| "restore path contains NUL".to_string())?;
    let mut buffer = vec![0i8; 1024];
    let code = unsafe {
        daomaivm_vz_restore_validate(
            path.as_ptr(),
            cpus,
            (memory_mb as u64).saturating_mul(1024 * 1024),
            buffer.as_mut_ptr(),
            buffer.len(),
        )
    };
    if code == 0 {
        return Ok(());
    }
    let message = unsafe { CStr::from_ptr(buffer.as_ptr()) }
        .to_string_lossy()
        .into_owned();
    Err(format!("native restore validation failed ({code}): {message}"))
}

#[cfg(not(target_os = "macos"))]
fn native_probe() -> Result<(), String> {
    Err("native macOS helper is only available on macOS".to_string())
}

fn require_value(args: &[String], index: &mut usize, flag: &str) -> Result<String, String> {
    *index += 1;
    args.get(*index)
        .cloned()
        .filter(|value| !value.is_empty() && !value.contains('\0'))
        .ok_or_else(|| format!("{flag} requires a non-empty value"))
}

fn validate_start_args(args: &[String]) -> Result<(), String> {
    // argv[1] is the operation (`start`); flags begin at argv[2].
    let mut index = 2usize;
    let mut has_id = false;
    let mut has_kernel = false;
    let mut has_restore = false;
    let mut guest = String::new();
    while index < args.len() {
        match args[index].as_str() {
            "--id" => {
                let _ = require_value(args, &mut index, "--id")?;
                has_id = true;
            }
            "--kernel" => {
                let path = require_value(args, &mut index, "--kernel")?;
                if !Path::new(&path).is_file() {
                    return Err(format!("kernel path is not a regular file: {path}"));
                }
                has_kernel = true;
            }
            "--guest" => {
                guest = require_value(args, &mut index, "--guest")?;
                if guest != "linux" && guest != "macos" {
                    return Err(format!("unsupported guest: {guest}"));
                }
            }
            "--restore" => {
                let path = require_value(args, &mut index, "--restore")?;
                if !Path::new(&path).is_file() {
                    return Err(format!("restore image path is not a regular file: {path}"));
                }
                has_restore = true;
            }
            "--initrd" | "--system" | "--data" | "--serial" | "--control"
            | "--interface" => {
                let flag = args[index].clone();
                let _ = require_value(args, &mut index, &flag)?;
            }
            "--memory-mb" | "--cpus" => {
                let flag = args[index].clone();
                let value = require_value(args, &mut index, &flag)?;
                value.parse::<u32>().map_err(|_| format!("invalid numeric value: {value}"))?;
            }
            "--network" => {
                let value = require_value(args, &mut index, "--network")?;
                if value != "none" && value != "nat" && value != "lan" {
                    return Err(format!("unsupported network mode: {value}"));
                }
            }
            "--forward" => {
                let _ = require_value(args, &mut index, "--forward protocol")?;
                let _ = require_value(args, &mut index, "--forward host")?;
                let host_port = require_value(args, &mut index, "--forward host port")?;
                let guest_port = require_value(args, &mut index, "--forward guest port")?;
                host_port.parse::<u16>().map_err(|_| "invalid host port".to_string())?;
                guest_port.parse::<u16>().map_err(|_| "invalid guest port".to_string())?;
            }
            value => return Err(format!("unsupported start argument: {value}")),
        }
        index += 1;
    }
    if !has_id {
        return Err("start requires --id".to_string());
    }
    if has_kernel == has_restore {
        return Err("start requires exactly one of --kernel or --restore".to_string());
    }
    if has_restore && guest != "macos" {
        return Err("--restore requires --guest macos".to_string());
    }
    Ok(())
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let result = (|| -> Result<(), String> {
        let op = operation(args.get(1).map(String::as_str).unwrap_or(""))?;
        match op {
            Operation::Probe => native_probe(),
            Operation::Start => {
                validate_start_args(&args)?;
                if args.iter().any(|value| value == "--restore") {
                    #[cfg(target_os = "macos")]
                    {
                        let restore_index = args.iter().position(|value| value == "--restore").unwrap();
                        let restore_path = args.get(restore_index + 1).ok_or("--restore requires a path")?;
                        let data_path = args.iter().position(|value| value == "--data")
                            .and_then(|index| args.get(index + 1))
                            .ok_or("macOS restore start requires --data")?;
                        let cpus = args.iter().position(|value| value == "--cpus")
                            .and_then(|index| args.get(index + 1))
                            .and_then(|value| value.parse::<u32>().ok()).unwrap_or(0);
                        let memory = args.iter().position(|value| value == "--memory-mb")
                            .and_then(|index| args.get(index + 1))
                            .and_then(|value| value.parse::<u32>().ok()).unwrap_or(0);
                        let handle = native_restore_start(restore_path, data_path, cpus, memory)?;
                        println!("ok: macOS restore VM started");
                        // The launcher owns this child process. Keeping the
                        // process alive keeps the framework VM retained; the
                        // typed process stop path terminates/reaps it.
                        std::mem::forget(handle);
                        loop { std::thread::park(); }
                    }
                    #[cfg(not(target_os = "macos"))]
                    {
                        return Err("native macOS lifecycle unavailable on this host".to_string());
                    }
                }
                Err("native Linux start is not enabled until the device-attachment smoke passes".to_string())
            }
            Operation::Stop => Err("native stop is not enabled until the macOS lifecycle smoke passes".to_string()),
            Operation::Serve => serve(),
        }
    })();
    match result {
        Ok(()) => println!("ok"),
        Err(error) => {
            eprintln!("error: {error}");
            std::process::exit(2);
        }
    }
}
