#!/usr/bin/env python3
"""
Imports generated icon images (.jpg/.png) into Coolinar/Coolinar/Assets.xcassets/Products/<key>.imageset/
using scripts/process_icon.swift (removes white exterior background, auto-crops, and outputs 256x256 transparent PNG).

Usage:
  python3 scripts/import_icons_to_xcassets.py <icon_key>=<path> ...
"""
import json
import os
import subprocess
import sys

ASSETS_DIR = "Coolinar/Coolinar/Assets.xcassets/Products"
PROCESSOR = "scripts/process_icon.swift"


def import_icon(icon_key: str, src_path: str) -> None:
    imageset_dir = os.path.join(ASSETS_DIR, f"{icon_key}.imageset")
    os.makedirs(imageset_dir, exist_ok=True)
    dst_png = os.path.join(imageset_dir, f"{icon_key}.png")

    subprocess.run(
        ["swift", PROCESSOR, src_path, dst_png],
        check=True,
    )

    contents = {
        "images": [
            {"filename": f"{icon_key}.png", "idiom": "universal"}
        ],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(imageset_dir, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(contents, f, indent=2)
    print(f"Imported {icon_key} -> {dst_png}")


def main() -> None:
    os.makedirs(ASSETS_DIR, exist_ok=True)
    root_contents = {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}}
    with open(os.path.join(ASSETS_DIR, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(root_contents, f, indent=2)

    for arg in sys.argv[1:]:
        if "=" not in arg:
            continue
        key, path = arg.split("=", 1)
        import_icon(key.strip(), path.strip())


if __name__ == "__main__":
    main()
