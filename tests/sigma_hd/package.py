"""Private disposable Garage export only. PNG bytes bypass texture import."""
from hashlib import sha256
from pathlib import Path
import sys

SOURCE = Path(__file__).resolve().parent
FILES = {
    "sigma_hd/anticipation.bin": "1018cfef9d37ef21c3b2ddd9948f6a6069a24c02f80e6e9cb2707749a160b7bd",
    "sigma_hd/front.bin": "77c8f8f4f6b61335cb61f5a57beb27c41b27e74fb8fa4dde9b9634bb91df9b88",
    "sigma_hd/garage.gd": "c53f865ddfda59e0988b09749d64d54437e4aed0395ac61a70148cdb5731af81",
    "sigma_hd/idle.bin": "345ce5ff40a2f232b5aff18183afb76e8b7c3f160699b2ee31e6a021175052ad",
    "sigma_hd/recovery.bin": "ed9709a7c46b41a3096cc4f35bb9855a57a7f4064abbfeedaa85a0fbf4a36a04",
    "sigma_entrance/atlas.bin": "add10d2672678568d32ceedbfd01e60eb2ce9175bf667c7aef8bae32033f51cd",
    "sigma_entrance/garage.gd": "0543513f1be614e8aae115febfbb221218593c3bd10ec2d5999b5249caaebc0a",
    "sigma_entrance/garage.tscn": "d9f47c317e206258ded8de69cd581b4a04789c48e00c8b164f3fb1fc8bcf4eac",
}
PROJECT = "39c92dc79d1936e97e4a89996aa130875f49bd4675e2f89e1db12f0ad729d13d"
EXPORT_PRESETS = "f9d8191b7bb399294e6e6e50b1d0e20f586c8c01a4c20d69cfa051e966a99256"
BINS = [n for n in FILES if n.endswith(".bin")]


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
    if sha256(manifest.encode()).hexdigest() != "920cf35e74a57757d217a649ab8096b9d26e89a5e83dd810578e5bc260bfcf5a":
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
    elif mode in ("sigma_entrance", "ordinary"):
        sys.path.insert(0, str(SOURCE.parents[1] / "scripts"))
        from check_icon_pack import directory
        verify(directory(Path(path).read_bytes()), mode == "sigma_entrance")
    else:
        raise ValueError(mode)
