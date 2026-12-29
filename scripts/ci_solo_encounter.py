"""One reviewed Solo successor. No fallback to unsandboxed execution."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

BASE = "255f35bd2d86d29522358423aac971558599056c"
RUNTIME = "0d6f8128fdb997129de890edc6ee89f5bbc9eb90"
TREE = "081a612e869749b03e1b96e01eac06ef2f5bca03"
COMBINED = "e1f292aaa3bd9854e8654805831750069ae17f9e"
NORMALIZED = "e9aedfd8461273642cc217658c597e5db9384d7f"
CONTROL = "62514987be9b01eba1cc49293a8dc3ad7ecad64896f6fb035b44059e031d4c32"
TRACE = "res://tests/frame_pacing/state_trace.gd"
ENGINE = "4.7.2.stable.official.ed1daf0bf"
GODOT = ["godot", "--headless", "--path", "."]


def require(ok, reason):
    if not ok:
        raise SystemExit(reason)


def digest(path):
    with open(path, "rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def guard(pr):
    repo = "pedro-ai-coder/aura-farmer-godot"
    require(pr["head"]["repo"]["full_name"] == pr["base"]["repo"]["full_name"] == repo
            and pr["head"]["ref"] == "cpk/parity/solo-encounter-001"
            and pr["base"]["ref"] == "main" and pr["base"]["sha"] == BASE
            and pr["head"]["sha"] == git("rev-parse", "HEAD"), "Unexpected PR")
    require(git("show", "-s", "--format=%P", "HEAD") == COMBINED
            and git("rev-parse", "HEAD~7") == "6b315061a724661b09bdf8ee62e9ed3379dff06f"
            and git("rev-parse", "HEAD~9") == RUNTIME
            and git("rev-parse", "HEAD~9^{tree}") == TREE
            and git("rev-parse", "HEAD~11") == BASE and not git("status", "--porcelain"),
            "Unexpected runtime tree, chain or workspace")
    ci = [".github/workflows/godot-ci.yml", "scripts/ci_solo_encounter.py"]
    require(git("diff", "--name-only", COMBINED, "HEAD").splitlines() == ci,
            "CI successor scope changed")
    require(git("diff", "--name-status", "--no-renames", BASE, "HEAD").splitlines() == [
        "M\t.github/workflows/godot-ci.yml",
        "A\tassets/production/flex/ink-cels.svg",
        "M\tscripts/arcade_presentation.gd",
        "A\tscripts/ci_solo_encounter.py",
        "A\tscripts/combat_ink.gd",
        "M\tscripts/entrance_choreography.gd",
        "M\tscripts/full_hero_atlases.gd",
        "M\tscripts/hero_clash_hud.gd",
        "M\tscripts/hero_entrance.gd",
        "M\tscripts/passive_feedback.gd",
        "M\tscripts/profile_store.gd",
        "M\tscripts/signal_breaker_garage.gd",
        "A\tscripts/signature_flex_art.gd",
        "A\tscripts/solo_encounter.gd",
        "M\tscripts/solo_run.gd",
        "M\tscripts/weapon_presentation.gd",
        "A\ttests/test_combat_presentation.gd",
        "M\ttests/test_hero_entrance.gd",
        "M\ttests/test_neon_menu_journey.gd",
        "M\ttests/test_profile_store.gd",
        "A\ttests/test_recovered_weapons.gd",
        "M\ttests/test_run_clock.gd",
        "M\ttests/test_signal_breaker_garage.gd",
        "A\ttests/test_solo_encounter.gd",
    ], "Combined scope changed")
    # Restore only CI paths to base in a private index. Never touch the checkout.
    with tempfile.TemporaryDirectory() as tmp:
        env = dict(os.environ, GIT_INDEX_FILE=str(Path(tmp) / "index"))
        subprocess.run(["git", "read-tree", "HEAD"], env=env, check=True)
        subprocess.run(["git", "restore", "--staged", "--source", BASE, "--", *ci],
                       env=env, check=True)
        tree = subprocess.check_output(["git", "write-tree"], env=env, text=True).strip()
        require(tree == NORMALIZED, "Combined source tree changed")
        print("Verified combined tree", tree)



def run(*args):
    result = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    for line in result.stdout.splitlines():
        print("  |", line)
    require(result.returncode == 0 and not re.search(
        r"SCRIPT ERROR:|Parse Error:|(^|\s)ERROR:|Failed to (load|open)", result.stdout, re.I),
        f"Failed {args}")


def mismatch(path, *args):
    result = subprocess.run([*GODOT, "--script", TRACE, "--", *args],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    expected = f"""Godot Engine v{ENGINE} - https://godotengine.org

ERROR: Irregular-frame state/RNG/event/camera hashes equal {path}
   at: push_error (core/variant/variant_utility.cpp:1023)
   GDScript backtrace (most recent call first):
       [0] measure (res://tests/frame_pacing/state_trace.gd:60)
"""
    require(result.returncode == 1 and result.stdout == expected.encode(), "Unexpected mismatch")
    print("Confirmed exact rejection", path)


# Identical external probe on both trees. Capture before any subsequent start_run.
RETRY = """extends SceneTree

func _initialize() -> void:
    call_deferred("probe")

func probe() -> void:
    var game = load("res://scenes/main.tscn").instantiate()
    root.add_child(game)
    game.set_process(false)
    game.profile["settings"]["reducedMotion"] = true
    game.start_run(1)
    var path := "user://profile_v2.json"
    var seed := FileAccess.get_file_as_bytes(path)
    game.mode = "lost"
    game.wave = 4
    game._show_ui()
    var previous: String = game.run_id
    game.retry_button.pressed.emit()
    var after := FileAccess.get_file_as_bytes(path)
    var ok: bool = not seed.is_empty() and seed == after and game.run_id != previous
    ok = ok and game.mode == "playing" and game.wave == 1 and game.hero_index == 1
    game.queue_free()
    quit(0 if ok else 1)
"""


def retry_profile(role, profile, reference, output):
    data = profile.read_bytes()
    require(json.loads(data)["settings"]["reducedMotion"] is True, "Retry seed missing")
    if role == "base":
        output.write_bytes(data)
    else:
        require(data == reference.read_bytes(), "Immediate Retry profile mismatch")


def inside(role, host_net):
    require(os.readlink("/proc/self/ns/net") != host_net and
            all(name not in os.environ for name in ("GITHUB_TOKEN", "GH_TOKEN", "GITHUB_ENV"))
            and not any(shutil.which(tool) for tool in ("git", "gh", "curl", "ssh", "sudo")),
            "Isolation missing")
    for name in Path("/inputs").read_text().splitlines():
        require(os.statvfs(name).f_flag & os.ST_RDONLY, f"Writable input {name}")
    print("Verified read-only tracked inputs and private network namespace", role)
    require(subprocess.check_output(["godot", "--version"], text=True).strip() == ENGINE, "Engine")
    if role == "prepare":
        run("python3", "scripts/sync_approved_assets.py")
        run(*GODOT, "--import")
        return
    run(*GODOT, "--script", "/retry.gd")
    profile = Path("/out/data/godot/app_userdata/Aura Farmer/profile_v2.json")
    retry_profile(role, profile, Path("/expected.profile"), Path("/out/retry.profile"))
    print("Immediate Retry profile SHA-256", digest(profile))
    run(*GODOT, "--script", "res://tests/test_run_clock.gd")
    require(profile.is_file() and profile.stat().st_size > 0, "Missing profile")
    Path("/out/profile.sha").write_text(digest(profile))
    print("Clock profile SHA-256", digest(profile))
    if role == "base":
        run(*GODOT, "--script", TRACE, "--", "--record", "/out/control.json")
        return
    require(digest("/control.json") == CONTROL, "Unknown Linux B")
    run(*GODOT, "--script", "res://tests/test_solo_encounter.gd")
    run(*GODOT, "--script", "res://tests/first_playable/test_factory_routes.gd")
    run(*GODOT, "--script", "res://tests/test_combat_presentation.gd")
    run(*GODOT, "--script", "res://tests/test_recovered_weapons.gd")
    # Includes seeded RNG, Ruin Alley, playable slice, profile, smoke and B comparison.
    os.environ["GODOT_STATE_REFERENCE"] = "/control.json"
    run("bash", "scripts/validate.sh")
    mismatch("res://tests/frame_pacing/baseline_states.json", "--source-main")
    data = Path("/control.json").read_bytes()
    altered = data.replace(b'"flex": "3', b'"flex": "4')
    require(sum(a != b for a, b in zip(data, altered)) == 1, "Expected one Flex edit")
    Path("/out/bad.json").write_bytes(altered)
    mismatch("/out/bad.json", "--expected", "/out/bad.json")


def isolate(project, root, role, engine, before):
    # Only tracked files enter the namespace. Godot generates adjacent sidecars
    # in disposable directories. No host checkout, home, sockets or Git metadata.
    paths = git("-C", str(project), "ls-files").splitlines()
    out = root / role
    out.mkdir()
    # Godot atomically replaces even unchanged tracked font import descriptors.
    # Only disposable copies of these exact sidecars can be replaced during import.
    stage = root / (role + ".project")
    stage.mkdir()
    fonts = [n for n in paths if n.endswith(".ttf.import")]
    for name in fonts:
        (stage / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(project / name, stage / name)
    manifest = root / (role + ".paths")
    manifest.write_text("\n".join(n for n in paths if n not in fonts))
    args = ["--unshare-all", "--unshare-user", "--unshare-net", "--disable-userns", "--die-with-parent", "--new-session",
            "--cap-drop", "ALL", "--clearenv", "--proc", "/proc", "--dev", "/dev",
            "--tmpfs", "/tmp", "--bind", str(out), "/out",
            "--ro-bind", str(manifest), "/inputs", "--ro-bind", __file__, "/check.py",
            "--ro-bind", engine, "/bin/godot", "--symlink", "/bin", "/usr/bin",
            "--symlink", "/usr/lib", "/lib", "--symlink", "/usr/lib64", "/lib64"]
    for key, value in dict(PATH="/bin", HOME="/out", XDG_DATA_HOME="/out/data",
                           XDG_CONFIG_HOME="/out/config", XDG_CACHE_HOME="/out/cache",
                           PYTHONDONTWRITEBYTECODE="1", LANG="C.UTF-8").items():
        args += ["--setenv", key, value]
    for folder in ("/usr/lib/x86_64-linux-gnu", "/usr/lib64", "/usr/share/fonts",
                   "/etc/fonts", "/usr/lib/python%d.%d" % sys.version_info[:2]):
        args += ["--ro-bind", folder, folder]
    args += ["--ro-bind", os.path.realpath(sys.executable), "/bin/python3"]
    for tool in "node bash sh dirname mktemp timeout tee grep rm".split():
        args += ["--ro-bind", os.path.realpath(shutil.which(tool)), "/bin/" + tool]
    binds = []
    for name in paths:
        source = project / name
        require(source.is_file() and not source.is_symlink(), "Unexpected input")
        if name not in fonts:
            binds += ["--ro-bind", str(source), "/project/" + name]
    launch(args + ["--bind", str(stage), "/project"] + binds, "prepare")
    for name in fonts:
        copy = stage / name
        require(not copy.is_symlink() and digest(copy) == before[project / name],
                f"Import settings drift: {name}")
    require(all(digest(project / n) == before[project / n] for n in paths), "Import mutated input")
    tracked = set(paths)
    for item in stage.rglob("*"):
        name = item.relative_to(stage).as_posix()
        require(not item.is_symlink(), "Unexpected import link")
        if not item.is_dir() and not name.startswith(".godot/") and name not in tracked:
            require(item.suffix in (".import", ".uid") and name.rsplit(".", 1)[0] in tracked,
                    f"Unexpected import output: {name}")
    manifest.write_text("\n".join(paths))
    probe = root / (role + ".gd")
    probe.write_text(RETRY)
    args += ["--ro-bind", str(probe), "/retry.gd", "--ro-bind", str(stage), "/project",
             "--bind", str(stage / ".godot"), "/project/.godot"]
    if role == "candidate":
        args += ["--ro-bind", str(root / "base/control.json"), "/control.json",
                 "--ro-bind", str(root / "base/retry.profile"), "/expected.profile"]
    launch(args + binds, role)


def launch(args, role):
    with tempfile.TemporaryFile() as options:
        options.write(b"".join(os.fsencode(arg) + b"\0" for arg in args))
        options.seek(0)
        fd = options.fileno()
        subprocess.run(["bwrap", "--args", str(fd), "--chdir", "/project", "--",
                        "/bin/python3", "-I", "/check.py", role, os.readlink("/proc/self/ns/net")],
                       pass_fds=(fd,), stdin=subprocess.DEVNULL, check=True)


def main():
    guard(json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())["pull_request"])
    engine = os.path.realpath(shutil.which("godot"))
    require(digest(engine) == "8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e",
            "Unexpected Godot binary")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        base = root / "original"
        subprocess.run(["git", "worktree", "add", "--detach", base, BASE], check=True)
        projects = (base, Path.cwd())
        def snapshot():
            return {p / n: digest(p / n) for p in projects
                    for n in git("-C", str(p), "ls-files").splitlines()}
        before = snapshot()
        for p in projects:
            refs = p / "tests/frame_pacing"
            require(before[refs / "baseline_states.json"] == "aabcab9a44637390c16ccc2f632073dd6dde0c0c71011a1bc0e23d371715567c"
                    and before[refs / "main_a7695eb_windows_states.json"] == "554247dce786177147bc3928ba4964c41d45b26a6a20ddcf2baa11eb390cf56a", "A/W drift")
        try:
            isolate(base, root, "base", engine, before)
            require(digest(root / "base/control.json") == CONTROL, "Base recording drift")
            isolate(Path.cwd(), root, "candidate", engine, before)
            require((root / "base/profile.sha").read_bytes() == (root / "candidate/profile.sha").read_bytes(),
                    "Clock and retry profile mismatch")
        finally:
            require(snapshot() == before, "Input mutation")
            print("Verified unchanged SHA-256 digests for", len(before), "tracked inputs")


if __name__ == "__main__":
    if len(sys.argv) == 1:
        main()
    else:
        inside(*sys.argv[1:])
