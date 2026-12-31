"""Private disposable Garage export only. PNG bytes bypass texture import."""
from hashlib import sha256
from pathlib import Path
import sys

SOURCE = Path(__file__).resolve().parent
FILES = {
    "sigma_hd/cool-recovery.bin": "d6768f6d3dd57ac17d89fb8fb1d5826b1ee10348c21b808d0e8255b46b255b28",
    "sigma_hd/cool-idle.bin": "e4f554e1fafef47e4419addab62bc04ab136680155ad058395683369954e8bb1",
    "sigma_hd/cool-front.bin": "ec53ca0651c407ad3ae735b06881aca677406f4fb8a4bf16260a3402301e6ebc",
    "sigma_hd/cool-anticipation.bin": "caf95134a74a9c38be3ceef0ccd4097f171d86948811ccc08571560de55e1b00",
    "sigma_entrance/cool-atlas.bin": "c878c12e75151e28a4bbbb6f5083ab6da8fd68f14d244a423ded69a78ffa0639",
    "sigma_hd/anticipation.bin": "1018cfef9d37ef21c3b2ddd9948f6a6069a24c02f80e6e9cb2707749a160b7bd",
    "sigma_hd/front.bin": "77c8f8f4f6b61335cb61f5a57beb27c41b27e74fb8fa4dde9b9634bb91df9b88",
    "sigma_hd/garage.gd": "4862cb81dc27047ea61cc05f07e1df022084956a70cf77e8fc3c156af6d1501b",
    "sigma_hd/idle.bin": "345ce5ff40a2f232b5aff18183afb76e8b7c3f160699b2ee31e6a021175052ad",
    "sigma_hd/recovery.bin": "ed9709a7c46b41a3096cc4f35bb9855a57a7f4064abbfeedaa85a0fbf4a36a04",
    "sigma_entrance/atlas.bin": "add10d2672678568d32ceedbfd01e60eb2ce9175bf667c7aef8bae32033f51cd",
    "sigma_entrance/garage.gd": "b64c230acd0b1e8f42853b7d168e2eb4b2a3335769da92933b41004b76d3f8f8",
    "sigma_entrance/garage.tscn": "d9f47c317e206258ded8de69cd581b4a04789c48e00c8b164f3fb1fc8bcf4eac",
}
PROJECT = "39c92dc79d1936e97e4a89996aa130875f49bd4675e2f89e1db12f0ad729d13d"
EXPORT_PRESETS = "f9d8191b7bb399294e6e6e50b1d0e20f586c8c01a4c20d69cfa051e966a99256"
BINS = sorted(n for n in FILES if n.endswith(".bin"))


def checked(path, expected):
    data = path.read_bytes()
    if sha256(data).hexdigest() != expected:
        raise ValueError(f"Unexpected input: {path.name}")
    return data


def stage(root):
    project = root / "project.godot"
    presets = root / "export_presets.cfg"
    config = checked(project, PROJECT)
    web = checked(presets, EXPORT_PRESETS)
    if (root / "tests").exists() or root.resolve() == SOURCE.parents[1]:
        raise ValueError("Expected disposable project")
    files = {n: checked(SOURCE.parent / n, h) for n, h in FILES.items()}
    for directory in ("sigma_hd", "sigma_entrance"):
        (root / directory).mkdir()
    for name, data in files.items():
        if not name.endswith(".bin"):
            data = data.replace(b"res://tests/", b"res://")
        (root / name).write_bytes(data)
    project.write_bytes(config.replace(b"res://scenes/signal_breaker_garage.tscn",
                                       b"res://sigma_entrance/garage.tscn", 1))
    presets.write_bytes(web.replace(b'include_filter="',
                                    b'include_filter="' + ",".join(BINS).encode() + b",", 1))

    names = ["project.godot", "export_presets.cfg"] + sorted(FILES)
    manifest = "".join(n + " " + sha256((root / n).read_bytes()).hexdigest() + "\n" for n in names)
    print(manifest)
    if sha256(manifest.encode()).hexdigest() != "7c1f31f3c32f391253c87db87ac4dc1dc9c45cd1126cd599201b906189e1f7ff":
        raise ValueError("Unexpected staged Garage inventory")
    print("Verified Sigma HD staging", sha256(manifest.encode()).hexdigest())


def verify(entries, preview):
    actual = sorted(p for p in entries if p.startswith(("sigma_hd/", "sigma_entrance/", "tests/")))
    expected = BINS + ["sigma_hd/garage.gdc", "sigma_hd/garage.gd.remap",
                       "sigma_entrance/garage.tscn.remap", "sigma_entrance/garage.gdc",
                       "sigma_entrance/garage.gd.remap"]
    if actual != (sorted(expected) if preview else []):
        raise ValueError(f"Unexpected Garage inventory: {actual}")
    print("Garage pack entries:", len(actual))


if __name__ == "__main__":
    mode, path = sys.argv[1:]
    if mode == "stage":
        stage(Path(path))
    elif mode in ("cool_kid_hd", "ordinary"):
        sys.path.insert(0, str(SOURCE.parents[1] / "scripts"))
        from check_icon_pack import directory
        verify(directory(Path(path).read_bytes()), mode == "cool_kid_hd")
    else:
        raise ValueError(mode)
