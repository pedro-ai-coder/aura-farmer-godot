"""Check the exact illustrated atlas inputs and the Web export boundary."""

import argparse
import hashlib
import json
from pathlib import Path
import struct

from check_icon_pack import directory

ART = "assets/art-candidates/enemies/illustrated-v1"
ROOT = Path(__file__).resolve().parents[1]
LAB = {"scripts/review/enemy_v2.gdc", "scripts/review/enemy_v2.gd.remap"}


def validate_sources() -> list[dict]:
    folder = ROOT / ART
    rows = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))["subjects"]
    ids = {row["id"] for row in rows}
    bindings = [row["runtime_id"] for row in rows if row["runtime_id"]]
    if len(rows) != 16 or len(ids) != 16 or set(folder.glob("*.png")) != {folder / f"{key}.png" for key in ids}:
        raise ValueError("Expected the sixteen inventoried illustrated atlases")
    rules = (ROOT / "scripts/solo_enemy_rules.gd").read_text(encoding="utf-8")
    catalog = next(line for line in rules.splitlines() if line.startswith("const DATA: Dictionary = "))
    required = set(json.loads(catalog.split(" = ", 1)[1])) - {"terminal"}
    if len(bindings) != 16 or set(bindings) != required:
        raise ValueError("Expected one atlas per canonical combat ID, excluding the objective")
    for row in rows:
        source = (folder / f"{row['id']}.png").read_bytes()
        if hashlib.sha256(source).hexdigest() != row["sha256"]:
            raise ValueError(f"Illustrated atlas checksum mismatch: {row['id']}")
        if source[:16] != b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" or source[24:26] != bytes([8, 6]):
            raise ValueError(f"Expected an 8-bit RGBA atlas: {row['id']}")
        width, height = struct.unpack_from(">II", source, 16)
        expected = 20 if row.get("tyrant", False) else 16
        if len(row["frames"]) != expected or len(row["anchors"]) != expected:
            raise ValueError(f"Incomplete cel inventory: {row['id']}")
        for (x, y, w, h), (foot_x, foot_y) in zip(row["frames"], row["anchors"], strict=True):
            if not (0 <= x < x + w <= width and 0 <= y < y + h <= height and 0 <= foot_x < w and 0 <= foot_y < h):
                raise ValueError(f"Cel or anchor out of bounds: {row['id']}")
    if sum(len(row["frames"]) for row in rows) != 276:
        raise ValueError("Expected exactly 276 authored cels")
    print(f"PASS: 16 exact illustrated atlases, 276 cels, {len(bindings)} assigned combat IDs")
    return rows


def check_pack(pack: Path, review: bool) -> None:
    paths = set(directory(pack.read_bytes()))
    entries = {path for path in paths if path.startswith(f"{ART}/")}
    if review:
        rows = validate_sources()
        expected = {f"{ART}/manifest.json", *(f"{ART}/{row['id']}.png.import" for row in rows)}
        if entries != expected or not LAB <= paths:
            raise ValueError("The review pack is missing artwork or the restored Enemy V2 Lab")
    elif entries or LAB & paths or any(path.startswith("qa/passive_vfx_lab/") for path in paths):
        raise ValueError("Illustrated candidates or Lab resources leaked into the ordinary Web pack")
    print(f"PASS: {'protected review' if review else 'ordinary Web'} illustrated art and Lab boundary")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--review", type=Path)
    mode.add_argument("--stock", type=Path)
    args = parser.parse_args()
    if args.review or args.stock:
        check_pack(args.review or args.stock, bool(args.review))
    else:
        validate_sources()
