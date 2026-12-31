"""Private disposable Garage export only. PNG bytes bypass texture import."""
from hashlib import sha256
from pathlib import Path
import sys

SOURCE = Path(__file__).resolve().parent
FILES = {
    "sigma_entrance/alpha-chad-atlas.bin": "7e83f426d823e4570c8bd8a06b0f706f90695b647220e514a4ac745516cb0320",
    "sigma_entrance/atlas.bin": "add10d2672678568d32ceedbfd01e60eb2ce9175bf667c7aef8bae32033f51cd",
    "sigma_entrance/block-queen-atlas.bin": "8838b6be490ff3cd7b19ae9f3bb628d3ea0e5b8d2d14d2b02782876bed2a628e",
    "sigma_entrance/byte-baddie-atlas.bin": "451db999d9c8ac864f080b40abb07c6ed92ac374cd6416368efa65057d659bac",
    "sigma_entrance/cool-atlas.bin": "8f78d935f210229c4733dafd4183118aa073176c3fe989d5fdfc7b7e130e438a",
    "sigma_entrance/garage.gd": "95c65067a30d3b32488d7607a5193899310986b600b6455cb1fe95666f713789",
    "sigma_entrance/garage.tscn": "d9f47c317e206258ded8de69cd581b4a04789c48e00c8b164f3fb1fc8bcf4eac",
    "sigma_entrance/pixel-vixen-atlas.bin": "2f6fe04e3e93d7dbf3fd726c80e5ed0e1181abc5f0a1f89e69744ebdee1b3467",
    "sigma_hd/alpha-chad-anticipation.bin": "6f31611a9fd458744e174653cc6acc10d9699dd6dda7b943ef1bee1354e78f3b",
    "sigma_hd/alpha-chad-front.bin": "37c51f3ea5e84ca46d519d548bfcac59a2c71ac9d534db00732d13d3a79abb42",
    "sigma_hd/alpha-chad-idle.bin": "1b95e716a81d099e8523da02d854119f87aa93e66134db2ce217c26dbc3a8670",
    "sigma_hd/alpha-chad-recovery.bin": "d3fb9fb540c432c14e05e82285e873e287ef8500b73edd726f177a776e8ac460",
    "sigma_hd/anticipation.bin": "1018cfef9d37ef21c3b2ddd9948f6a6069a24c02f80e6e9cb2707749a160b7bd",
    "sigma_hd/block-queen-anticipation.bin": "405a35e9b710693b73c07c37610be880f556cb8c7dbd3b82674b34b8686315d6",
    "sigma_hd/block-queen-front.bin": "53e239a9479789b17d65c66c5d540faf66c9e52d08a4c1006c862a2abb38b308",
    "sigma_hd/block-queen-idle.bin": "eb2621bb4a4a4ace96b07eb3153a72e0ee2ab372806ea1120a2b2cd9e64beaca",
    "sigma_hd/block-queen-recovery.bin": "696fddd6152b2386636f73d12081472b5d6ba830758feed9b0f20883db812370",
    "sigma_hd/byte-baddie-anticipation.bin": "3a10857ea9bb82685ae571543b0408ea99fa4bd0ef8192f0c75878202e13f8d9",
    "sigma_hd/byte-baddie-front.bin": "f14f8f3b1470fce964ac3c38bb2cf07144a8ad754fe82ac0a531fdfc8ad4cdb1",
    "sigma_hd/byte-baddie-idle.bin": "ffc7755759c2354db7e596cb6a28cac3bb093f7cc82e5f8cf2b283b012cc88bc",
    "sigma_hd/byte-baddie-recovery.bin": "4d8aae1dc15060a23467b013583816dcb8260acf08ce6051feb4f8cd61b34bc5",
    "sigma_hd/cool-anticipation.bin": "caf95134a74a9c38be3ceef0ccd4097f171d86948811ccc08571560de55e1b00",
    "sigma_hd/cool-front.bin": "ec53ca0651c407ad3ae735b06881aca677406f4fb8a4bf16260a3402301e6ebc",
    "sigma_hd/cool-idle.bin": "e4f554e1fafef47e4419addab62bc04ab136680155ad058395683369954e8bb1",
    "sigma_hd/cool-recovery.bin": "d6768f6d3dd57ac17d89fb8fb1d5826b1ee10348c21b808d0e8255b46b255b28",
    "sigma_hd/front.bin": "77c8f8f4f6b61335cb61f5a57beb27c41b27e74fb8fa4dde9b9634bb91df9b88",
    "sigma_hd/garage.gd": "461e63551dd0d6b24898f03af22b44421be07d8c17b7071d086a1d3ec44d4a4d",
    "sigma_hd/idle.bin": "345ce5ff40a2f232b5aff18183afb76e8b7c3f160699b2ee31e6a021175052ad",
    "sigma_hd/pixel-vixen-anticipation.bin": "23b92fe9d12e9b151b8ee8b7976530a6d0c3339f0398da59caf99ef355560ed2",
    "sigma_hd/pixel-vixen-front.bin": "25bf0a7740c33588389a43d108dbc0a8fe9d575ad74ca12a41f20bc3964d0d51",
    "sigma_hd/pixel-vixen-idle.bin": "c9cab01fd11d3a5f9d57c85267017f87187c2cbed0c43e59e083c868fe480b27",
    "sigma_hd/pixel-vixen-recovery.bin": "fba2052947cfc994bbcd8058d302369760c3dcb0fb65fcdd4bf6c9d45213a0af",
    "sigma_hd/recovery.bin": "ed9709a7c46b41a3096cc4f35bb9855a57a7f4064abbfeedaa85a0fbf4a36a04",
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
    if sha256(manifest.encode()).hexdigest() != "9d7a9734af189ac4c9b63c89960ce8a2aee00917dc2cf4d6508842a072ff16ec":
        raise ValueError("Unexpected staged Garage inventory")
    print("Verified roster HD staging", sha256(manifest.encode()).hexdigest())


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
    elif mode in ("roster_hd", "ordinary"):
        sys.path.insert(0, str(SOURCE.parents[1] / "scripts"))
        from check_icon_pack import directory
        verify(directory(Path(path).read_bytes()), mode == "roster_hd")
    else:
        raise ValueError(mode)
