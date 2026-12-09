#!/usr/bin/env python3
"""Fetch only macos.zip from the official Godot 4.5.1 template archive.

Uses normal HTTPS Range requests and ZIP metadata; never installs globally.
"""
import argparse
import binascii
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import zipfile
import zlib

URL = "https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/Godot_v4.5.1-stable_export_templates.tpz"
# Content-Length verified on the versioned official asset; each Range verifies it again.
ARCHIVE_BYTES = 1355592535


def request_range(spec, limit, folder, name):
    body, header = folder / name, folder / (name + ".headers")
    subprocess.run(["curl", "-fL", "--silent", "--show-error", "--retry", "2",
                    "--connect-timeout", "20", "--max-time", "600",
                    "--max-filesize", str(limit), "--range", spec,
                    "--dump-header", str(header), "--output", str(body), URL], check=True)
    content_range = next((line.partition(":")[2].strip() for line in reversed(header.read_text().splitlines())
                          if line.lower().startswith("content-range:")), "")
    if not content_range.startswith("bytes "):
        raise RuntimeError("Official server did not honor the byte range; refusing a partial/unknown archive.")
    bounds, total = content_range[6:].split("/")
    start, end = map(int, bounds.split("-"))
    if int(total) != ARCHIVE_BYTES or (spec[0] != "-" and spec != f"{start}-{end}"):
        raise RuntimeError("Server returned a different asset size or byte range.")
    if body.stat().st_size != end - start + 1:
        raise RuntimeError("Downloaded byte count does not match Content-Range.")
    return body, start, int(total)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=Path(__file__).parent / "cache" / "macos-4.5.1.zip")
    args = parser.parse_args()
    dest = args.output.resolve()
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists():
        with zipfile.ZipFile(dest) as archive:
            if archive.testzip() is not None:
                raise RuntimeError("Existing template has a corrupt member.")
        print(f"Verified existing template: {dest}")
        return
    with tempfile.TemporaryDirectory(prefix="nightmail-template-") as work:
        work = Path(work)
        tail_path, tail_start, total = request_range(f"{ARCHIVE_BYTES-131072}-{ARCHIVE_BYTES-1}", 131072, work, "tail")
        tail = tail_path.read_bytes()
        pos = tail.rfind(b"PK\x05\x06")
        if pos < 0:
            raise RuntimeError("ZIP end directory record is absent.")
        _, disk, directory_disk, _, count, directory_size, directory_offset, _ = struct.unpack_from("<4s4H2LH", tail, pos)
        if disk or directory_disk or directory_offset == 0xFFFFFFFF:
            raise RuntimeError("Unsupported multi-disk/ZIP64 template archive.")
        if directory_offset >= tail_start:
            directory = tail[directory_offset-tail_start:directory_offset-tail_start+directory_size]
        else:
            part, _, _ = request_range(f"{directory_offset}-{directory_offset+directory_size-1}", directory_size, work, "directory")
            directory = part.read_bytes()
        position, entry = 0, None
        for _ in range(count):
            if directory[position:position+4] != b"PK\x01\x02":
                raise RuntimeError("Malformed ZIP central directory.")
            method = struct.unpack_from("<H", directory, position+10)[0]
            crc, compressed, unpacked = struct.unpack_from("<3L", directory, position+16)
            name_len, extra_len, comment_len = struct.unpack_from("<3H", directory, position+28)
            offset = struct.unpack_from("<L", directory, position+42)[0]
            name = directory[position+46:position+46+name_len].decode("utf-8")
            if name == "templates/macos.zip":
                entry = dict(method=method, crc=crc, compressed=compressed, unpacked=unpacked, offset=offset)
                break
            position += 46 + name_len + extra_len + comment_len
        if entry is None:
            raise RuntimeError("Official archive does not contain templates/macos.zip.")
        offset = entry["offset"]
        local, _, _ = request_range(f"{offset}-{offset+29}", 30, work, "local-header")
        local_bytes = local.read_bytes()
        if local_bytes[:4] != b"PK\x03\x04":
            raise RuntimeError("Malformed ZIP local header.")
        name_len, extra_len = struct.unpack_from("<2H", local_bytes, 26)
        data_start = offset + 30 + name_len + extra_len
        print(f"Fetching macOS member: {entry['compressed'] / 1024**2:.1f} MiB of {total / 1024**2:.1f} MiB official archive", flush=True)
        payload, _, _ = request_range(f"{data_start}-{data_start+entry['compressed']-1}", entry["compressed"], work, "payload")
        decoded = work / "macos.zip"
        inflater = zlib.decompressobj(-15) if entry["method"] == 8 else None
        if entry["method"] not in (0, 8):
            raise RuntimeError("Unsupported compression method.")
        crc, size = 0, 0
        with payload.open("rb") as source, decoded.open("wb") as output:
            while chunk := source.read(1024 * 1024):
                chunk = inflater.decompress(chunk) if inflater else chunk
                output.write(chunk)
                crc, size = binascii.crc32(chunk, crc), size + len(chunk)
            if inflater:
                chunk = inflater.flush()
                output.write(chunk)
                crc, size = binascii.crc32(chunk, crc), size + len(chunk)
        if size != entry["unpacked"] or crc & 0xFFFFFFFF != entry["crc"]:
            raise RuntimeError("ZIP member integrity check failed.")
        with zipfile.ZipFile(decoded) as archive:
            if archive.testzip() is not None:
                raise RuntimeError("macOS template inner archive failed CRC verification.")
            if not any(name.endswith("godot_macos_release.universal") for name in archive.namelist()):
                raise RuntimeError("Expected Universal 2 release runtime is absent.")
        dest.write_bytes(decoded.read_bytes())
        provenance = {"official_source": URL, "godot_version": "4.5.1.stable", "archive_bytes": total,
                      "member": "templates/macos.zip", "member_crc32": f"{crc & 0xFFFFFFFF:08x}",
                      "sha256": hashlib.sha256(dest.read_bytes()).hexdigest(), "bytes": size}
        dest.with_suffix(".provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")
        print(f"Verified official macOS release template: {dest}")


if __name__ == "__main__":
    main()
