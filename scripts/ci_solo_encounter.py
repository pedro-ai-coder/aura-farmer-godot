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
    require(git("show", "-s", "--format=%P", "HEAD") == RUNTIME
            and git("rev-parse", "HEAD^1^{tree}") == TREE
            and git("rev-parse", "HEAD~3") == BASE and not git("status", "--porcelain"),
            "Unexpected runtime tree, chain or workspace")
    require(git("diff", "--name-status", "--no-renames", BASE, RUNTIME).splitlines() == [
        "A\tscripts/solo_encounter.gd", "M\tscripts/solo_run.gd",
        "M\ttests/test_run_clock.gd", "A\ttests/test_solo_encounter.gd"],
        "Runtime scope changed")
    require(git("diff", "--name-status", "--no-renames", RUNTIME, "HEAD").splitlines() == [
        "M\t.github/workflows/godot-ci.yml", "A\tscripts/ci_solo_encounter.py"],
        "CI scope changed")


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


def inside(role, host_net):
    require(os.readlink("/proc/self/ns/net") != host_net and
            all(name not in os.environ for name in ("GITHUB_TOKEN", "GH_TOKEN", "GITHUB_ENV"))
            and not any(shutil.which(tool) for tool in ("git", "gh", "curl", "ssh", "sudo")),
            "Isolation missing")
    for name in Path("/inputs").read_text().splitlines():
        require(os.statvfs(name).f_flag & os.ST_RDONLY, f"Writable input {name}")
    print("Verified read-only tracked inputs and private network namespace", role)
    require(subprocess.check_output(["godot", "--version"], text=True).strip() == ENGINE, "Engine")
    run("python3", "scripts/sync_approved_assets.py")
    run(*GODOT, "--import")
    run(*GODOT, "--script", "res://tests/test_run_clock.gd")
    profile = Path("/out/data/godot/app_userdata/Aura Farmer/profile_v2.json")
    require(profile.is_file() and profile.stat().st_size > 0, "Missing profile")
    Path("/out/profile.sha").write_text(digest(profile))
    print("Clock profile SHA-256", digest(profile))
    if role == "base":
        run(*GODOT, "--script", TRACE, "--", "--record", "/out/control.json")
        return
    require(digest("/control.json") == CONTROL, "Unknown Linux B")
    run(*GODOT, "--script", "res://tests/test_solo_encounter.gd")
    run(*GODOT, "--script", "res://tests/first_playable/test_factory_routes.gd")
    # Includes seeded RNG, Ruin Alley, playable slice, profile, smoke and B comparison.
    os.environ["GODOT_STATE_REFERENCE"] = "/control.json"
    run("bash", "scripts/validate.sh")
    mismatch("res://tests/frame_pacing/baseline_states.json", "--source-main")
    data = Path("/control.json").read_bytes()
    altered = data.replace(b'"flex": "3', b'"flex": "4')
    require(sum(a != b for a, b in zip(data, altered)) == 1, "Expected one Flex edit")
    Path("/out/bad.json").write_bytes(altered)
    mismatch("/out/bad.json", "--expected", "/out/bad.json")


def isolate(project, root, role, engine):
    # Only tracked files enter the namespace. Godot generates adjacent sidecars
    # in disposable directories. No host checkout, home, sockets or Git metadata.
    paths = git("-C", str(project), "ls-files").splitlines()
    out = root / role
    out.mkdir()
    manifest = root / (role + ".paths")
    manifest.write_text("\n".join(paths))
    args = ["--unshare-all", "--unshare-user", "--unshare-net", "--disable-userns", "--die-with-parent", "--new-session",
            "--cap-drop", "ALL", "--clearenv", "--proc", "/proc", "--dev", "/dev",
            "--tmpfs", "/tmp", "--bind", str(out), "/out", "--dir", "/project",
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
    if role == "candidate":
        args += ["--ro-bind", str(root / "base/control.json"), "/control.json"]
    for name in paths:
        source = project / name
        require(source.is_file() and not source.is_symlink(), "Unexpected input")
        args += ["--ro-bind", str(source), "/project/" + name]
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
            isolate(base, root, "base", engine)
            require(digest(root / "base/control.json") == CONTROL, "Base recording drift")
            isolate(Path.cwd(), root, "candidate", engine)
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
