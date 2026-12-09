#!/usr/bin/env python3
"""Read Godot 4 PCK v2/v3 directories and verify shipped resource integrity.

Format reference: Godot 4.5.1 core/io/file_access_pack.cpp.
This inspects a normal, unencrypted standalone PCK; it does not unpack files.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct


def audit(path):
    path = Path(path)
    total = path.stat().st_size
    entries = []
    with path.open("rb") as stream:
        def read(size):
            data = stream.read(size)
            if len(data) != size:
                raise ValueError("Truncated PCK")
            return data
        def u32():
            return struct.unpack("<I", read(4))[0]
        def u64():
            return struct.unpack("<Q", read(8))[0]
        if u32() != 0x43504447:
            raise ValueError("Not a standalone Godot PCK")
        version = u32()
        engine = [u32(), u32(), u32()]
        flags = u32()
        if version not in (2, 3) or flags & 1 or flags & 4:
            raise ValueError("Only unencrypted, nonsparse PCK v2/v3 supported")
        base = u64()
        if version == 3:
            directory = u64()
            if directory >= total:
                raise ValueError("PCK directory outside file")
            stream.seek(directory)
        else:
            read(64)
        count = u32()
        if count > 100000:
            raise ValueError("Unreasonable resource count")
        for _ in range(count):
            length = u32()
            if length > 65536:
                raise ValueError("Unreasonable resource name")
            name = read(length).rstrip(b"\0").decode("utf-8")
            offset, size = u64(), u64()
            digest = read(16).hex()
            resource_flags = u32()
            if resource_flags:
                raise ValueError(f"Unexpected encrypted/removal resource: {name}")
            if offset + base + size > total:
                raise ValueError(f"Resource outside PCK: {name}")
            entries.append({"path": name, "bytes": size, "offset": offset + base, "md5": digest})
        for entry in entries:
            stream.seek(entry["offset"])
            if hashlib.md5(read(entry["bytes"])).hexdigest() != entry["md5"]:
                raise ValueError(f"Resource checksum mismatch: {entry['path']}")
    forbidden = [e["path"] for e in entries if any(part in e["path"].split("/") for part in ("tools", "tests", "cache", "releases")) or "_test." in e["path"]]
    if forbidden:
        raise ValueError(f"Development-only resources shipped: {forbidden}")
    return {"format": version, "engine": engine, "pck_bytes": total,
            "resource_count": len(entries), "integrity": "all_md5_verified",
            "development_resources": [], "resources": sorted(entries, key=lambda e: e["bytes"], reverse=True)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pck", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = audit(args.pck)
    data = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.write_text(data)
    else:
        print(data, end="")
