#!/usr/bin/env python3
"""Subset CJK fonts in a disposable build snapshot, preserving source fonts.

Requires fontTools 4.69.1. Install locally with:
python3 -m pip install --target godot/tools/vendor fonttools==4.69.1
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent / "vendor"))

TEXT_SUFFIXES = {".gd", ".tscn", ".tres", ".godot", ".json", ".txt", ".md", ".csv"}
FONTS = {"NotoSansCJKsc-Regular.otf": "NightmailText", "NotoSerifCJKsc-Regular.otf": "NightmailDisplay"}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_texts(project):
    return [p for p in project.rglob("*") if p.is_file() and p.suffix in TEXT_SUFFIXES
            and not any(part in (".godot", "tools") for part in p.relative_to(project).parts)]


def build_subsets(project):
    from fontTools import subset, __version__
    from fontTools.ttLib import TTFont
    project = Path(project)
    required = set(range(32, 127))
    texts = source_texts(project)
    for path in texts:
        value = path.read_text()
        required.update(ord(c) for c in value if c.isprintable())
        # Include characters encoded in GDScript/JSON Unicode string escapes.
        required.update(int(value, 16) for value in re.findall(r"\\u([0-9a-fA-F]{4})", value))
    optional = set(range(0x2000, 0x2070)) | set(range(0x3000, 0x3040)) | set(range(0xff00, 0xfff0))
    report = {"fonttools": __version__, "required_codepoints": [f"U+{cp:04X}" for cp in sorted(required)], "fonts": []}
    notices = ["Nightmail build font subsets\n", "These modified fonts remain licensed under SIL Open Font License 1.1.",
               "Original full fonts: Noto CJK, https://github.com/notofonts/noto-cjk", "See OFL.txt for the complete license.",
               "Subset operation retains all printable source characters, ASCII and available punctuation.",
               "Primary family/PostScript names are changed to NightmailText and NightmailDisplay; these are not upstream fonts.\n"]
    for old_name, family in FONTS.items():
        original = project / "type" / old_name
        if not original.exists():
            raise RuntimeError(f"Expected source font missing: {original}")
        font = TTFont(original)
        cmap = font.getBestCmap()
        missing = sorted(required - set(cmap))
        if missing:
            raise RuntimeError(f"Original font lacks source characters ({old_name}): " + " ".join(f"{chr(cp)} U+{cp:04X}" for cp in missing))
        notices.append(f"{family}: derived from {old_name}; {font['name'].getDebugName(0)}")
        original_bytes, original_hash = original.stat().st_size, digest(original)
        options = subset.Options()
        options.ignore_missing_unicodes = False
        options.name_IDs = ["*"]
        options.name_languages = ["*"]
        options.notdef_outline = True
        sub = subset.Subsetter(options=options)
        sub.populate(unicodes=required | (optional & set(cmap)))
        sub.subset(font)
        # OFL permits modification, but modified primary names must not use RFNs.
        # Rename all primary identification records, even though this upstream
        # OFL file does not declare a specific reserved name.
        name_values = {1: family, 2: "Regular", 3: f"Nightmail:{family}:1.0", 4: f"{family} Regular",
                       6: f"{family}-Regular", 16: family, 17: "Regular", 18: f"{family} Regular",
                       21: family, 22: "Regular", 25: family}
        for record in list(font["name"].names):
            if record.nameID in name_values:
                font["name"].setName(name_values[record.nameID], record.nameID,
                                     record.platformID, record.platEncID, record.langID)
        if "CFF " in font:
            cff = font["CFF "].cff
            cff.fontNames = [f"{family}-Regular"]
            top = cff.topDictIndex[0]
            top.FamilyName, top.FullName = family, f"{family} Regular"
            if hasattr(top, "FDArray"):
                for index, fd in enumerate(top.FDArray):
                    if hasattr(fd, "FontName"):
                        fd.FontName = f"{family}-Regular-{index}"
        new_name = f"{family}-Regular.otf"
        output = original.with_name(new_name)
        font.save(output)
        verify = TTFont(output)
        missing_after = sorted(required - set(verify.getBestCmap()))
        if missing_after:
            raise RuntimeError(f"Subset introduced missing characters: {missing_after}")
        for record in verify["name"].names:
            if record.nameID in name_values and "Noto" in record.toUnicode():
                raise RuntimeError("Subset retained an upstream primary font name")
        for path in texts:
            value = path.read_text()
            replacement = value.replace(f"res://type/{old_name}", f"res://type/{new_name}")
            if replacement != value:
                path.write_text(replacement)
        original.unlink()
        original.with_suffix(original.suffix + ".import").unlink(missing_ok=True)
        report["fonts"].append({"original": old_name, "modified": new_name,
                               "original_bytes": original_bytes, "subset_bytes": output.stat().st_size,
                               "original_sha256": original_hash, "subset_sha256": digest(output),
                               "required_missing_before": [], "required_missing_after": [],
                               "retained_codepoints": len(verify.getBestCmap())})
    (project / "type" / "FONTLOG.txt").write_text("\n".join(notices) + "\n")
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path, help="Disposable build snapshot only; never the live source project")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.snapshot.resolve() == Path(__file__).resolve().parent.parent:
        raise SystemExit("Refusing to replace fonts in the live source project")
    args.output.write_text(json.dumps(build_subsets(args.snapshot), ensure_ascii=False, indent=2) + "\n")
