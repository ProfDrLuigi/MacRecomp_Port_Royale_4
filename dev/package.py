#!/usr/bin/env python3
"""Build a Port Royale 4 wrapper from the verified private PCNative app."""
from pathlib import Path
import argparse
import hashlib
import json
import plistlib
import shutil
import subprocess
import tempfile

DEV = Path(__file__).resolve().parent
PROFILE = json.loads((DEV / "profile.json").read_text())


def run(*args):
    subprocess.run([str(x) for x in args], check=True)


def checked_copy(source, destination, expected):
    if hashlib.sha256(source.read_bytes()).hexdigest() != expected:
        raise ValueError(f"Unrecognized component: {source.name}")
    shutil.copy2(source, destination)


def add_runtime(original, contents):
    run("codesign", "--verify", "--deep", "--strict", original)
    src = original / "Contents"
    resources = src / "Resources"
    target = contents / "Resources"
    info = plistlib.loads((src / "Info.plist").read_bytes())
    if info.get("PCNativeGameVersion") != PROFILE["game_version"] or info.get("CFBundleShortVersionString") != "1.0.1":
        raise ValueError("Expected the complete PCNative Port Royale 4.app 1.0.1")
    manifest = plistlib.loads((resources / "Runtime.plist").read_bytes())
    images = {row["name"]: row["sha256"] for row in PROFILE["images"]}
    if (manifest["Images"] != images or manifest["RendererSHA256"] != PROFILE["renderer_sha256"]
            or not manifest["MSLRobustVector"] or manifest["Assets"]["patch.fuk"] != PROFILE["patch_sha256"]):
        raise ValueError("Unexpected game or renderer build")
    checked_copy(src / "MacOS/PortRoyale4Game", contents / "MacOS/PortRoyale4Game", PROFILE["native_sha256"])
    shutil.copytree(src / "Frameworks", contents / "Frameworks", symlinks=True)
    shutil.copytree(resources / "vulkan", target / "vulkan")
    shutil.copytree(resources / "Notices", target / "Notices")
    shutil.copy2(resources / "Runtime.plist", target / "Runtime.plist")
    (target / "Runtime").mkdir()
    for entry in PROFILE["images"]:
        if entry["source"] in ("dxvk", "system"):
            name = entry["name"]
            checked_copy(resources / "GameData" / name, target / "Runtime" / name, entry["sha256"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--local-app", type=Path, help="Complete signed PCNative app 1.0.1")
    source.add_argument("--installer-only", action="store_true", help="Local installer requiring a full Mac app at import")
    parser.add_argument("--icon", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.absolute()
    if output.exists() or output.suffix != ".app":
        parser.error("Provide a new .app output path")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        app = Path(temp) / "Port Royale 4.app"
        contents = app / "Contents"
        mac = contents / "MacOS"
        res = contents / "Resources"
        mac.mkdir(parents=True)
        res.mkdir()
        if args.local_app:
            add_runtime(args.local_app.resolve(strict=True), contents)
        for file in ("profile.json", "THIRD_PARTY_NOTICES.md"):
            shutil.copy2(DEV / file, res / file)
        shutil.copy2(DEV.parent / "LICENSE", res / "LICENSE")
        shutil.copy2(args.icon, res / "PortRoyale4.icns")
        plist = {
            "CFBundleIdentifier": "org.pcnative.port-royale-4.wrapper",
            "CFBundleName": "Port Royale 4", "CFBundleDisplayName": "Port Royale 4",
            "CFBundleExecutable": "PortRoyale4", "CFBundlePackageType": "APPL",
            "CFBundleIconFile": "PortRoyale4.icns", "CFBundleShortVersionString": "1.0.0",
            "CFBundleVersion": "1", "LSMinimumSystemVersion": "26.6",
            "LSApplicationCategoryType": "public.app-category.games", "NSHighResolutionCapable": True,
            "PCNativeGameVersion": PROFILE["game_version"], "CFBundleDevelopmentRegion": "en"
        }
        (contents / "Info.plist").write_bytes(plistlib.dumps(plist))
        run("xcrun", "clang", "-arch", "arm64", "-fobjc-arc", "-mmacosx-version-min=26.6", "-O2",
            "-Wall", "-Wextra", "-Wno-deprecated-declarations", "-Wno-unused-parameter",
            "-framework", "AppKit", "-framework", "Security", "-framework", "UniformTypeIdentifiers",
            "-framework", "CoreFoundation", "-lz", DEV / "launcher.c", DEV / "language_picker.m",
            DEV / "import.m", DEV / "overlay.m", "-o", mac / "PortRoyale4")
        run("codesign", "--force", "--sign", "-", app)
        run("codesign", "--verify", "--deep", "--strict", app)
        app.rename(output)
    print(output)


if __name__ == "__main__":
    main()
