#!/usr/bin/env python3
"""Build a reproducible, locally ad-hoc-signed Godot macOS release.

All importing/exporting happens in a snapshot, never the live project.
This script does not install templates or change macOS security settings.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import tempfile
import zipfile
from audit_pck import audit as audit_pck

TOOLS = Path(__file__).resolve().parent
PROJECT = TOOLS.parent
ROOT = PROJECT.parent
DEFAULT_GODOT = ROOT / "tools/engine-cache/Godot.app/Contents/MacOS/Godot"
DEFAULT_TEMPLATE = TOOLS / "cache/macos-4.5.1.zip"
SKIP = {".godot", ".git", ".DS_Store", "tools", "tests", "export_presets.cfg"}


def sha256(path):
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(chunk)
    return result.hexdigest()


def run(command, log, timeout=180):
    result = subprocess.run([str(x) for x in command], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, timeout=timeout)
    log.write_text(result.stdout)
    if result.returncode or "ERROR:" in result.stdout or "Parse Error:" in result.stdout:
        raise RuntimeError(f"Build step failed (exit {result.returncode}); inspect {log}\n{result.stdout[-2500:]}")
    return result.stdout


def snapshot(source, target):
    def ignore(folder, names):
        return [name for name in names if name in SKIP or name.endswith(".tmp")]
    shutil.copytree(source, target, ignore=ignore, symlinks=True)
    for item in target.rglob("*"):
        if item.is_symlink():
            raise RuntimeError(f"Project snapshot includes a symlink; use self-contained assets: {item}")


def make_preset(template, title, version, bundle_id):
    # JSON string quoting is valid for these Godot string values, not shell quoting.
    quote = lambda value: json.dumps(str(value), ensure_ascii=False)
    return f'''[preset.0]
name="macOS Release"
platform="macOS"
runnable=true
advanced_options=true
export_filter="all_resources"
include_filter="*.txt,*.md"
exclude_filter="tools/*,tests/*,*_test.gd"
export_path=""
script_export_mode=2

[preset.0.options]
custom_template/debug={quote(template)}
custom_template/release={quote(template)}
application/bundle_identifier={quote(bundle_id)}
application/short_version={quote(version)}
application/version={quote(version)}
application/app_category="Adventure-games"
display/high_res=true
binary_format/architecture="universal"
codesign/codesign=1
notarization/notarization=0
texture_format/s3tc_bptc=true
texture_format/etc2_astc=true
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=PROJECT)
    parser.add_argument("--godot", type=Path, default=DEFAULT_GODOT)
    parser.add_argument("--template", type=Path, default=DEFAULT_TEMPLATE)
    parser.add_argument("--output", type=Path, default=TOOLS / "releases")
    parser.add_argument("--title", default="北汐邮路")
    parser.add_argument("--version", default="0.3.0")
    parser.add_argument("--build-id", default=datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ"))
    parser.add_argument("--skip-smoke", action="store_true", help="Build only; manifest explicitly marks startup untested.")
    parser.add_argument("--release-label", choices=("development_snapshot", "release_candidate"), default="development_snapshot")
    parser.add_argument("--subset-fonts", action="store_true", help="Subset and rename fonts in build snapshot; requires local fontTools.")
    parser.add_argument("--bundle-id", help="Override app identifier; development snapshots otherwise get unique IDs to avoid UI automation ambiguity.")
    args = parser.parse_args()
    project, godot, template = args.project.resolve(), args.godot.resolve(), args.template.resolve()
    if not (project / "project.godot").is_file():
        raise SystemExit("No project.godot found.")
    if not godot.is_file() or not os.access(godot, os.X_OK):
        raise SystemExit(f"Godot executable missing: {godot}")
    if not template.is_file():
        raise SystemExit(f"Official template missing: {template}\nRun tools/fetch_macos_template.py first.")
    version = subprocess.check_output([str(godot), "--version"], text=True).strip()
    if not version.startswith("4.5.1.stable"):
        raise SystemExit(f"Expected Godot 4.5.1 to match template; got {version}")
    if any(c in args.title + args.build_id for c in ("/", "\\", "\0")) or args.build_id in (".", ".."):
        raise SystemExit("Title/build ID must be a single safe path component.")
    release = args.output.resolve() / args.build_id
    release.mkdir(parents=True, exist_ok=False)
    logs = release / "logs"
    logs.mkdir()
    app = release / f"{args.title}.app"
    suffix = re.sub(r"[^a-z0-9]", "", args.build_id.lower())
    bundle_id = args.bundle_id or (f"local.nightmail.snapshot.b{suffix}" if args.release_label == "development_snapshot" else "local.nightmail.northtides")
    if not re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", bundle_id):
        raise SystemExit("Invalid bundle identifier")
    with tempfile.TemporaryDirectory(prefix="nightmail-release-") as temp:
        staged = Path(temp) / "project"
        snapshot(project, staged)
        source_files = {str(file.relative_to(staged)): sha256(file)
                        for file in sorted(staged.rglob("*")) if file.is_file()}
        # Archive the exact source before any build-only settings/font changes.
        source_zip = release / "Godot-project.zip"
        with zipfile.ZipFile(source_zip, "w", zipfile.ZIP_DEFLATED) as archive:
            for name in source_files:
                archive.write(staged / name, f"nightmail-godot/{name}")
            for file in TOOLS.glob("*.py"):
                archive.write(file, f"nightmail-godot/tools/{file.name}")
        font_report = None
        if args.subset_fonts:
            from subset_fonts import build_subsets
            font_report = build_subsets(staged)
            (release / "font-subset-report.json").write_text(json.dumps(font_report, ensure_ascii=False, indent=2) + "\n")
        # Official macOS exporter requires both import targets for Universal 2.
        # Apply only to the build snapshot; gameplay/source ownership is untouched.
        settings = staged / "project.godot"
        text = settings.read_text()
        if args.release_label == "development_snapshot":
            title = json.dumps(f"{args.title} · 开发快照 {args.build_id}", ensure_ascii=False)
            text = re.sub(r"(?m)^config/name=.*$", f"config/name={title}", text)
        text = re.sub(r"(?m)^textures/vram_compression/import_(?:s3tc_bptc|etc2_astc)=.*\n?", "", text)
        additions = "textures/vram_compression/import_s3tc_bptc=true\ntextures/vram_compression/import_etc2_astc=true\n"
        if "[rendering]" not in text:
            text += "\n[rendering]\n" + additions
        else:
            text = text.replace("[rendering]", "[rendering]\n" + additions, 1)
        settings.write_text(text)
        (staged / "export_presets.cfg").write_text(make_preset(template, args.title, args.version, bundle_id))
        run([godot, "--headless", "--path", staged, "--editor", "--import", "--quit"], logs / "import.log")
        run([godot, "--headless", "--path", staged, "--export-release", "macOS Release", app], logs / "export.log", 300)
        with (app / "Contents/Info.plist").open("rb") as stream:
            info = plistlib.load(stream)
        binary = app / "Contents/MacOS" / info["CFBundleExecutable"]
        if not binary.is_file() or not os.access(binary, os.X_OK):
            raise RuntimeError("Export lacks an executable application binary.")
        packs = list((app / "Contents/Resources").glob("*.pck"))
        if len(packs) != 1 or not packs[0].stat().st_size:
            raise RuntimeError("Export must contain one nonempty project PCK.")
        resource_audit = audit_pck(packs[0])
        (release / "resource-manifest.json").write_text(json.dumps(resource_audit, ensure_ascii=False, indent=2) + "\n")
        architecture = run(["file", binary], logs / "architecture.log")
        run(["codesign", "--verify", "--deep", "--strict", app], logs / "signature.log")
        smoke = "not_run"
        if not args.skip_smoke:
            run([binary, "--headless", "--quit-after", "120", "--log-file", logs / "runtime-engine.log", "--", "--test-run"],
                logs / "startup-smoke.log", 60)
            smoke = "headless_120_frames_passed"
        bundle_zip = release / f"{args.title}-macOS.zip"
        run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", app, bundle_zip], logs / "archive.log", 300)
        manifest = {"build_id": args.build_id, "built_utc": datetime.now(timezone.utc).isoformat(),
                    "kind": "official_godot_template_release", "release_label": args.release_label,
                    "godot": version, "title": args.title,
                    "template_sha256": sha256(template), "binary_sha256": sha256(binary),
                    "pck_sha256": sha256(packs[0]), "zip_sha256": sha256(bundle_zip),
                    "source_sha256": source_files, "architecture": architecture.strip(),
                    "build_settings": {"import_s3tc_bptc": True, "import_etc2_astc": True},
                    "font_subsets": font_report is not None,
                    "bundle_id": bundle_id,
                    "signing": "local_ad_hoc", "notarized": False, "startup_test": smoke,
                    "gui_test": "not_run", "gameplay_test": "not_run", "app": str(app)}
        (release / "build-manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
        (release / "开始游玩.txt").write_text(
            f"北汐邮路 · {'开发快照（非最终交付）' if args.release_label == 'development_snapshot' else '待验收发布候选'}\n\n双击“{args.title}.app”开始。\n"
            "本包使用 Godot 4.5.1 官方 macOS release 模板，支持 Apple Silicon 与 Intel。\n"
            "构建使用本地临时签名，未经 Apple 公证；不代表可在任意另一台 Mac 无提示启动。\n"
            "Godot-project.zip 是可在 Godot 4.5.1 打开的项目源码。\n"
            "build-manifest.json 和 logs 记录本次构建及验证范围。\n"
            "Godot 引擎许可证：https://godotengine.org/license/\n")
    (args.output.resolve() / "latest.json").write_text(json.dumps({"release": str(release), "app": str(app)}, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"release": str(release), "app": str(app), "startup": smoke}, ensure_ascii=False))


if __name__ == "__main__":
    main()
