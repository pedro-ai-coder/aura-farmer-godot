"""Record the published Web files and the assets in the actual Godot pack."""

import argparse
import hashlib
import json
from pathlib import Path

from check_icon_pack import directory


ENTRANCE_SCRIPTS = (
    "entrance_cast.gd",
    "entrance_choreography.gd",
    "entrance_stage.gd",
    "hero_entrance.gd",
)


def write_manifest(output: Path, commit: str, engine: str, executable: str, review: str) -> None:
    pack_name = f"{executable}.pck"
    pack = (output / pack_name).read_bytes()
    entries = set(directory(pack))
    required = {f"scripts/{name}{suffix}" for name in ENTRANCE_SCRIPTS for suffix in (".remap", "c")}
    if missing := sorted(required - entries):
        raise ValueError(f"Hero Entrance resources missing from Web pack: {missing}")

    pack_sha = hashlib.sha256(pack).hexdigest()
    manifest_name = "asset-manifest.json"
    files = {}
    for path in sorted(output.iterdir()):
        if not path.is_file() or path.name in ("build.json", manifest_name):
            continue
        digest = pack_sha if path.name == pack_name else hashlib.sha256(path.read_bytes()).hexdigest()
        files[path.name] = {"bytes": path.stat().st_size, "sha256": digest}

    manifest = {
        "commit": commit,
        "files": files,
        "packAssets": sorted(path for path in entries if path.startswith(("assets/", ".godot/imported/"))),
    }
    metadata = {
        "commit": commit,
        "engine": engine,
        "executable": executable,
        "packSha256": pack_sha,
        "assetManifest": f"/{manifest_name}",
    }
    if review:
        metadata["review"] = review
    (output / manifest_name).write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    (output / "build.json").write_text(json.dumps(metadata) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("commit")
    parser.add_argument("engine")
    parser.add_argument("executable")
    parser.add_argument("review")
    args = parser.parse_args()
    write_manifest(args.output, args.commit, args.engine, args.executable, args.review)
