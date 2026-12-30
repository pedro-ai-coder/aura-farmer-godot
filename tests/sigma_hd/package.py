"""Private disposable Garage export only. PNG bytes bypass texture import."""
from hashlib import sha256
from pathlib import Path
import sys

SOURCE = Path(__file__).resolve().parent
FILES = {
    "anticipation.bin": "1018cfef9d37ef21c3b2ddd9948f6a6069a24c02f80e6e9cb2707749a160b7bd",
    "front.bin": "77c8f8f4f6b61335cb61f5a57beb27c41b27e74fb8fa4dde9b9634bb91df9b88",
    "garage.gd": "01639aa74198f8e0424e864b38e1baaa756408ce6cd3ed43c19f3ba4a4da36bb",
    "garage.tscn": "507476c07032f4a790058547882bd0c1ca78a002a355ee92f6a47a4e2460ec7b",
    "idle.bin": "345ce5ff40a2f232b5aff18183afb76e8b7c3f160699b2ee31e6a021175052ad",
    "recovery.bin": "ed9709a7c46b41a3096cc4f35bb9855a57a7f4064abbfeedaa85a0fbf4a36a04",
}
PROJECT = "39c92dc79d1936e97e4a89996aa130875f49bd4675e2f89e1db12f0ad729d13d"
EXPORT_PRESETS = "f9d8191b7bb399294e6e6e50b1d0e20f586c8c01a4c20d69cfa051e966a99256"
BINS = ["sigma_hd/" + n for n in FILES if n.endswith(".bin")]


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
    files = {n: checked(SOURCE / n, h) for n, h in FILES.items()}
    out = root / "sigma_hd"
    out.mkdir()
    for name, data in files.items():
        if not name.endswith(".bin"):
            data = data.replace(b"res://tests/sigma_hd/", b"res://sigma_hd/")
        (out / name).write_bytes(data)
    project.write_bytes(config.replace(b"res://scenes/signal_breaker_garage.tscn",
                                       b"res://sigma_hd/garage.tscn", 1))
    presets.write_bytes(web.replace(b'include_filter="',
                                    b'include_filter="' + ",".join(BINS).encode() + b",", 1))

    names = ["project.godot", "export_presets.cfg"] + sorted("sigma_hd/" + f.name for f in out.iterdir())
    manifest = "".join(n + " " + sha256((root / n).read_bytes()).hexdigest() + "\n" for n in names)
    if sha256(manifest.encode()).hexdigest() != "4cca8f3197ce3ab24daf7ccec6e55a487720fe15dba484246281a79660a3afcf":
        raise ValueError("Unexpected staged Garage inventory")
    print("Verified Sigma HD staging", sha256(manifest.encode()).hexdigest())


def verify(entries, preview):
    actual = sorted(p for p in entries if p.startswith(("sigma_hd/", "tests/")))
    expected = BINS + ["sigma_hd/garage.gdc", "sigma_hd/garage.gd.remap",
                       "sigma_hd/garage.tscn.remap"]
    if actual != (sorted(expected) if preview else []):
        raise ValueError(f"Unexpected Garage inventory: {actual}")
    print("Garage pack entries:", len(actual))


if __name__ == "__main__":
    mode, path = sys.argv[1:]
    if mode == "stage":
        stage(Path(path))
    elif mode in ("sigma_hd", "ordinary"):
        sys.path.insert(0, str(SOURCE.parents[1] / "scripts"))
        from check_icon_pack import directory
        verify(directory(Path(path).read_bytes()), mode == "sigma_hd")
    else:
        raise ValueError(mode)
