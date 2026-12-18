use std::env;
use std::fs::{remove_file, File, OpenOptions};
use std::io::{self, Read, Seek, SeekFrom, Write};
use std::path::Path;

const MAGIC: u32 = 0xed26_ff3a;
const CHUNK_RAW: u16 = 0xcac1;
const CHUNK_FILL: u16 = 0xcac2;
const CHUNK_DONT_CARE: u16 = 0xcac3;
const CHUNK_CRC32: u16 = 0xcac4;
const MAX_OUTPUT: u64 = 16 * 1024 * 1024 * 1024;
const MAX_CHUNKS: u32 = 1_048_576;
const MAX_HEADER: u16 = 4096;
const BUFFER_SIZE: usize = 1024 * 1024;
const LP_GEOMETRY_MAGIC: u32 = 0x616c_4467;
const LP_HEADER_MAGIC: u32 = 0x414c_5030;

fn u16_at(b: &[u8], at: usize) -> u16 {
    u16::from_le_bytes([b[at], b[at + 1]])
}

fn u32_at(b: &[u8], at: usize) -> u32 {
    u32::from_le_bytes([b[at], b[at + 1], b[at + 2], b[at + 3]])
}

fn invalid(message: &str) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, message)
}

fn copy_raw(source: &mut File, target: &mut File, mut bytes: u64) -> io::Result<()> {
    let mut buffer = vec![0u8; BUFFER_SIZE];
    while bytes != 0 {
        let count = bytes.min(buffer.len() as u64) as usize;
        source.read_exact(&mut buffer[..count])?;
        target.write_all(&buffer[..count])?;
        bytes -= count as u64;
    }
    Ok(())
}

fn write_fill(target: &mut File, mut bytes: u64, pattern: [u8; 4]) -> io::Result<()> {
    let mut buffer = vec![0u8; BUFFER_SIZE];
    for (index, byte) in buffer.iter_mut().enumerate() {
        *byte = pattern[index & 3];
    }
    while bytes != 0 {
        let count = bytes.min(buffer.len() as u64) as usize;
        target.write_all(&buffer[..count])?;
        bytes -= count as u64;
    }
    Ok(())
}

fn copy_zeroes(target: &mut File, mut bytes: u64) -> io::Result<()> {
    let buffer = vec![0u8; BUFFER_SIZE];
    while bytes != 0 {
        let count = bytes.min(buffer.len() as u64) as usize;
        target.write_all(&buffer[..count])?;
        bytes -= count as u64;
    }
    Ok(())
}

fn read_u64(bytes: &[u8], offset: usize) -> u64 {
    u64::from_le_bytes(bytes[offset..offset + 8].try_into().expect("bounded u64"))
}

fn extract_logical_partition(super_path: &Path, partition_name: &str, target_path: &Path) -> io::Result<u64> {
    if partition_name.is_empty() || partition_name.len() > 35 || !partition_name.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-' || b == b'.') {
        return Err(invalid("logical partition name is invalid"));
    }
    if super_path == target_path {
        return Err(invalid("source and target must differ"));
    }
    let mut source = File::open(super_path)?;
    let mut geometry = [0u8; 64];
    source.seek(SeekFrom::Start(4096))?;
    source.read_exact(&mut geometry)?;
    if u32_at(&geometry, 0) != LP_GEOMETRY_MAGIC {
        return Err(invalid("super image has no liblp geometry"));
    }
    let metadata_size = u32_at(&geometry, 40) as usize;
    if metadata_size < 128 || metadata_size > 4 * 1024 * 1024 {
        return Err(invalid("liblp metadata size is invalid"));
    }
    let mut metadata = vec![0u8; metadata_size];
    source.seek(SeekFrom::Start(12288))?;
    source.read_exact(&mut metadata)?;
    if u32_at(&metadata, 0) != LP_HEADER_MAGIC {
        return Err(invalid("liblp metadata magic is invalid"));
    }
    let header_size = u32_at(&metadata, 8) as usize;
    let tables_size = u32_at(&metadata, 44) as usize;
    if header_size < 128 || header_size.checked_add(tables_size).filter(|end| *end <= metadata.len()).is_none() {
        return Err(invalid("liblp tables are invalid"));
    }
    let partition_offset = u32_at(&metadata, 80) as usize;
    let partition_count = u32_at(&metadata, 84) as usize;
    let partition_entry_size = u32_at(&metadata, 88) as usize;
    let extent_offset = u32_at(&metadata, 92) as usize;
    let extent_count = u32_at(&metadata, 96) as usize;
    let extent_entry_size = u32_at(&metadata, 100) as usize;
    if partition_entry_size < 52 || extent_entry_size < 24 || partition_count > 65536 || extent_count > 65536 {
        return Err(invalid("liblp table entry sizes are invalid"));
    }
    let table_end = header_size.checked_add(tables_size).ok_or_else(|| invalid("liblp table overflow"))?;
    let partitions_end = header_size.checked_add(partition_offset).and_then(|start| start.checked_add(partition_count.checked_mul(partition_entry_size)?));
    let extents_end = header_size.checked_add(extent_offset).and_then(|start| start.checked_add(extent_count.checked_mul(extent_entry_size)?));
    if partitions_end.filter(|end| *end <= table_end).is_none() || extents_end.filter(|end| *end <= table_end).is_none() {
        return Err(invalid("liblp table range is invalid"));
    }
    let mut selected_first = 0usize;
    let mut selected_count = 0usize;
    for index in 0..partition_count {
        let at = header_size + partition_offset + index * partition_entry_size;
        let end = metadata[at..at + 36].iter().position(|b| *b == 0).unwrap_or(36);
        let name = std::str::from_utf8(&metadata[at..at + end]).map_err(|_| invalid("liblp partition name is invalid"))?;
        if name == partition_name {
            selected_first = u32_at(&metadata, at + 40) as usize;
            selected_count = u32_at(&metadata, at + 44) as usize;
            break;
        }
    }
    if selected_count == 0 || selected_first.checked_add(selected_count).filter(|end| *end <= extent_count).is_none() {
        return Err(invalid("logical partition was not found"));
    }
    let mut output_size = 0u64;
    for index in selected_first..selected_first + selected_count {
        let at = header_size + extent_offset + index * extent_entry_size;
        let sectors = read_u64(&metadata, at);
        output_size = output_size.checked_add(sectors.checked_mul(512).ok_or_else(|| invalid("logical extent overflow"))?).ok_or_else(|| invalid("logical partition size overflow"))?;
    }
    if output_size == 0 || output_size > MAX_OUTPUT {
        return Err(invalid("logical partition output exceeds the safety limit"));
    }
    let mut target = OpenOptions::new().write(true).create_new(true).open(target_path)?;
    let result = (|| {
        target.set_len(output_size)?;
        let mut logical_offset = 0u64;
        for index in selected_first..selected_first + selected_count {
            let at = header_size + extent_offset + index * extent_entry_size;
            let sectors = read_u64(&metadata, at);
            let bytes = sectors.checked_mul(512).ok_or_else(|| invalid("logical extent overflow"))?;
            let target_type = u32_at(&metadata, at + 8);
            let target_data = read_u64(&metadata, at + 12);
            target.seek(SeekFrom::Start(logical_offset))?;
            match target_type {
                0 => {
                    source.seek(SeekFrom::Start(target_data.checked_mul(512).ok_or_else(|| invalid("physical extent overflow"))?))?;
                    copy_raw(&mut source, &mut target, bytes)?;
                }
                1 => copy_zeroes(&mut target, bytes)?,
                _ => return Err(invalid("unsupported logical extent target")),
            }
            logical_offset += bytes;
        }
        target.flush()?;
        Ok(output_size)
    })();
    if result.is_err() {
        drop(target);
        let _ = remove_file(target_path);
    }
    result
}

fn convert(source_path: &Path, target_path: &Path) -> io::Result<u64> {
    if source_path == target_path {
        return Err(invalid("source and target must differ"));
    }
    let mut source = File::open(source_path)?;
    let mut header = [0u8; 28];
    source.read_exact(&mut header)?;
    if u32_at(&header, 0) != MAGIC {
        return Err(invalid("Android sparse magic is invalid"));
    }
    if u16_at(&header, 4) != 1 {
        return Err(invalid("Android sparse version is unsupported"));
    }
    let file_header = u16_at(&header, 8);
    let chunk_header = u16_at(&header, 10);
    let block_size = u32_at(&header, 12) as u64;
    let total_blocks = u32_at(&header, 16) as u64;
    let total_chunks = u32_at(&header, 20);
    if file_header < 28 || file_header > MAX_HEADER || chunk_header < 12 || chunk_header > MAX_HEADER {
        return Err(invalid("Android sparse header size is invalid"));
    }
    if block_size == 0 || block_size > 1024 * 1024 || block_size % 4 != 0 {
        return Err(invalid("Android sparse block size is invalid"));
    }
    if total_chunks == 0 || total_chunks > MAX_CHUNKS {
        return Err(invalid("Android sparse chunk count is invalid"));
    }
    let logical_size = total_blocks.checked_mul(block_size).ok_or_else(|| invalid("Android sparse size overflow"))?;
    if logical_size == 0 || logical_size > MAX_OUTPUT {
        return Err(invalid("Android sparse output exceeds the safety limit"));
    }

    let mut target = OpenOptions::new().write(true).create_new(true).open(target_path)?;
    let result = (|| {
        target.set_len(logical_size)?;
        source.seek(SeekFrom::Start(file_header as u64))?;
        let mut chunk_header_bytes = vec![0u8; chunk_header as usize];
        let mut output_offset = 0u64;
        for _ in 0..total_chunks {
            source.read_exact(&mut chunk_header_bytes)?;
            let chunk_type = u16_at(&chunk_header_bytes, 0);
            let chunk_blocks = u32_at(&chunk_header_bytes, 4) as u64;
            let total_size = u32_at(&chunk_header_bytes, 8) as u64;
            let logical_length = chunk_blocks.checked_mul(block_size).ok_or_else(|| invalid("Android sparse chunk overflow"))?;
            let payload_size = total_size.checked_sub(chunk_header as u64).ok_or_else(|| invalid("Android sparse chunk size is invalid"))?;
            if output_offset.checked_add(logical_length).filter(|end| *end <= logical_size).is_none() {
                return Err(invalid("Android sparse chunk range is invalid"));
            }
            target.seek(SeekFrom::Start(output_offset))?;
            match chunk_type {
                CHUNK_RAW if payload_size == logical_length => copy_raw(&mut source, &mut target, payload_size)?,
                CHUNK_FILL if payload_size == 4 => {
                    let mut pattern = [0u8; 4];
                    source.read_exact(&mut pattern)?;
                    write_fill(&mut target, logical_length, pattern)?;
                }
                CHUNK_DONT_CARE if payload_size == 0 => {}
                CHUNK_CRC32 if payload_size == 4 && logical_length == 0 => {
                    let mut crc = [0u8; 4];
                    source.read_exact(&mut crc)?;
                }
                CHUNK_RAW | CHUNK_FILL | CHUNK_DONT_CARE | CHUNK_CRC32 => return Err(invalid("Android sparse chunk payload is invalid")),
                _ => return Err(invalid("Android sparse chunk type is unsupported")),
            }
            output_offset += logical_length;
        }
        if output_offset != logical_size {
            return Err(invalid("Android sparse chunks do not cover the image"));
        }
        target.flush()?;
        Ok(logical_size)
    })();
    if result.is_err() {
        drop(target);
        let _ = remove_file(target_path);
    }
    result
}

fn main() {
    let args: Vec<_> = env::args_os().collect();
    if args.len() == 5 && args[1] == "extract" {
        match extract_logical_partition(Path::new(&args[2]), args[3].to_str().unwrap_or(""), Path::new(&args[4])) {
            Ok(bytes) => println!("logical partition extraction complete: {bytes} bytes"),
            Err(error) => {
                eprintln!("logical partition extraction failed: {error}");
                std::process::exit(1);
            }
        }
        return;
    }
    if args.len() != 3 {
        eprintln!("usage: android-sparse-stream <source.sparse.img> <target.raw.img>");
        eprintln!("   or: android-sparse-stream extract <super.raw.img> <partition> <target.raw.img>");
        std::process::exit(2);
    }
    match convert(Path::new(&args[1]), Path::new(&args[2])) {
        Ok(bytes) => println!("android sparse conversion complete: {bytes} bytes"),
        Err(error) => {
            eprintln!("android sparse conversion failed: {error}");
            std::process::exit(1);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn push_u16(bytes: &mut Vec<u8>, value: u16) {
        bytes.extend_from_slice(&value.to_le_bytes());
    }

    fn push_u32(bytes: &mut Vec<u8>, value: u32) {
        bytes.extend_from_slice(&value.to_le_bytes());
    }

    #[test]
    fn converts_raw_fill_and_dont_care_chunks_with_bounded_format() {
        let unique = SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_nanos();
        let base = env::temp_dir();
        let source_path = base.join(format!("daomaivm-sparse-{unique}.img"));
        let target_path = base.join(format!("daomaivm-raw-{unique}.img"));
        let mut image = Vec::new();
        push_u32(&mut image, MAGIC);
        push_u16(&mut image, 1);
        push_u16(&mut image, 0);
        push_u16(&mut image, 28);
        push_u16(&mut image, 12);
        push_u32(&mut image, 4);
        push_u32(&mut image, 3);
        push_u32(&mut image, 3);
        push_u32(&mut image, 0);
        // One raw block.
        push_u16(&mut image, CHUNK_RAW);
        push_u16(&mut image, 0);
        push_u32(&mut image, 1);
        push_u32(&mut image, 16);
        image.extend_from_slice(b"ABCD");
        // One fill block.
        push_u16(&mut image, CHUNK_FILL);
        push_u16(&mut image, 0);
        push_u32(&mut image, 1);
        push_u32(&mut image, 16);
        image.extend_from_slice(&[0x11, 0x22, 0x33, 0x44]);
        // One don't-care block, which remains zero after set_len.
        push_u16(&mut image, CHUNK_DONT_CARE);
        push_u16(&mut image, 0);
        push_u32(&mut image, 1);
        push_u32(&mut image, 12);
        File::create(&source_path).unwrap().write_all(&image).unwrap();

        let size = convert(&source_path, &target_path).unwrap();
        assert_eq!(size, 12);
        let mut result = Vec::new();
        File::open(&target_path).unwrap().read_to_end(&mut result).unwrap();
        assert_eq!(&result, b"ABCD\x11\x22\x33\x44\0\0\0\0");
        let _ = remove_file(source_path);
        let _ = remove_file(target_path);
    }
}

