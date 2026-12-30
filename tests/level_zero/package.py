"""Stage only the reviewed Level Zero scene in an isolated Web build."""
from hashlib import sha256
from pathlib import Path
import sys

SOURCE = Path(__file__).resolve().parent
FILES = ("demo.gd", "demo.tscn", "garage.gd", "candidate_v1.gd")
PNG = "7510fb0805f8ec9afa2ce1148a6ca50e2bb996bbc721bc6a6c4a90d68ae67fcb"
ENTRY = "res://level_zero/demo.tscn"


def stage(root):
    inputs = [(SOURCE / name).read_bytes() for name in FILES]
    if sha256(b"".join(inputs)).hexdigest() != "37464c4e72685c19734501e14b29496ba79ae02c5b920d174e60ac81183d40c5":
        raise ValueError("Unreviewed demo source")
    image = (SOURCE / "imitation.png").read_bytes()
    if sha256(image).hexdigest() != PNG:
        raise ValueError("Wrong #115 image")
    project = root / "project.godot"
    config = project.read_text()
    old = 'run/main_scene="res://scenes/signal_breaker_garage.tscn"'
    if (root / "tests").exists() or config.count("run/main_scene=") != 1 or old not in config:
        raise ValueError("Expected isolated ordinary Garage copy")
    out = root / "level_zero"
    out.mkdir()
    for name, data in zip(FILES, inputs):
        (out / name).write_bytes(data.replace(b"res://tests/level_zero/", b"res://level_zero/"))
    (out / "imitation.png").write_bytes(image)
    (out / "imitation.png.import").write_text('[remap]\nimporter="keep"\n')
    project.write_text(config.replace(old, f'run/main_scene="{ENTRY}"'))


def verify(pack, demo):
    sys.path.insert(0, str(SOURCE.parents[1] / "scripts"))
    from check_icon_pack import directory
    entries = directory(pack.read_bytes())
    actual = {p for p in entries if p.startswith(("level_zero/", "tests/")) or "imitation.png" in p}
    expected = {"level_zero/" + name + ".remap" for name in FILES}
    expected.update("level_zero/" + name + "c" for name in FILES if name.endswith(".gd"))
    expected.add("level_zero/imitation.png")
    if actual != (expected if demo else set()):
        raise ValueError(f"Unexpected Level Zero inventory: {actual}")
    print("Level Zero pack entries:", len(actual))


if __name__ == "__main__":
    mode, path = sys.argv[1:]
    if mode == "stage":
        stage(Path(path))
    elif mode in ("level_zero", "ordinary"):
        verify(Path(path), mode == "level_zero")
    else:
        raise ValueError(mode)
