"""Sigma HD QA Preview. No fallback to unsandboxed execution."""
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
PARENT = "3f84e76051792d75795f4deafc47aa8e7511f006"
NORMALIZED = "6c196c1dde5ffff4001b45b8c2fed287058512aa"
HISTORICAL = "aabcab9a44637390c16ccc2f632073dd6dde0c0c71011a1bc0e23d371715567c"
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
    head = pr["head"]["sha"]
    require(pr["head"]["repo"]["full_name"] == pr["base"]["repo"]["full_name"] == repo
            and pr["head"]["ref"] == "cpk/qa/roster-hd-001"
            and pr["base"]["ref"] == "main" and pr["base"]["sha"] == BASE
            and os.environ["GITHUB_SHA"] == git("rev-parse", "HEAD")
            and git("show", "-s", "--format=%P", "HEAD") == f"{BASE} {head}"
            and git("rev-parse", "HEAD^{tree}") == git("rev-parse", head + "^{tree}")
            and git("show", "-s", "--format=%P", head) == PARENT
            and not git("status", "--porcelain"), "Unexpected PR, merge or checkout")
    ci = [".github/workflows/godot-ci.yml", "scripts/ci_sigma_hd.py"]
    require(git("diff", "--no-renames", "--name-status", PARENT, head).splitlines()
            == ["M\t" + name for name in ci]
            and all(git("ls-tree", head, name).startswith("100644 blob ") for name in ci),
            "CI successor scope changed")
    # Restore both CI paths to the pinned packaging parent in a private index. Never touch the checkout.
    with tempfile.TemporaryDirectory() as tmp:
        env = dict(os.environ, GIT_INDEX_FILE=str(Path(tmp) / "index"))
        subprocess.run(["git", "read-tree", "HEAD"], env=env, check=True)
        subprocess.run(["git", "restore", "--staged", "--source", PARENT, "--", *ci],
                       env=env, check=True)
        tree = subprocess.check_output(["git", "write-tree"], env=env, text=True).strip()
        require(tree == NORMALIZED, "Combined source tree changed")
        print("Verified combined tree", tree)



def run(*args):
    print("Starting", *args, flush=True)
    lines = []
    with subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) as result:
        for line in result.stdout:
            lines.append(line)
            print("  |", line, end="", flush=True)
    output = "".join(lines)
    require(result.returncode == 0 and not re.search(
        r"SCRIPT ERROR:|Parse Error:|(^|\s)ERROR:|Failed to (load|open)", output, re.I),
        f"Failed {args}")
    return output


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


def demo(args, root):
    # A separate process and output root keep the oracle outside the guest.
    out = root / "demo"
    profile = out / "data/godot/app_userdata/Aura Farmer/profile_v2.json"
    profile.parent.mkdir(parents=True)
    seed = b'{"runs":7}\n'
    profile.write_bytes(seed)
    launch(args, "demo")
    require(profile.resolve() == profile and profile.is_file() and profile.read_bytes() == seed,
            "Sigma HD changed the seeded profile")
    print("External profile bytes unchanged", digest(profile))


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
    if role == "demo":
        with tempfile.TemporaryDirectory() as tmp:
            for name in ("project.godot", "export_presets.cfg"):
                shutil.copyfile(name, Path(tmp) / name)
            run("timeout", "-k", "5", "60", "python3", "tests/sigma_hd/package.py", "stage", tmp)
        for slot in range(6):
            flags = ["--", str(slot)]
            log = run("timeout", "-k", "5", "90", *GODOT, "--script", "res://tests/sigma_hd/check.gd", *flags)
            require("PASS Garage HD: four poses, original geometry, identity release, reduced motion, empty fallback"
                    in log.splitlines(), "Garage check did not finish")
            log = run("timeout", "-k", "5", "90", *GODOT, "--script", "res://tests/sigma_entrance/check.gd", *flags)
            require("Entrance checks failed: false" in log.splitlines(), "Entrance check did not finish")
            log = run("timeout", "-k", "5", "90", *GODOT, "--script", "res://tests/sigma_entrance/narrow.gd", *flags)
            require("PASS narrow A/B, Replay, overlap rejection, Skip and HD reference release"
                    in log.splitlines(), "Narrow entrance check did not finish")
        return
    if role == "base":
        run(*GODOT, "--script", TRACE, "--", "--record", "/out/control.json")
        return
    control = digest("/control.json")
    require(control in (HISTORICAL, CONTROL), "Unknown simulation control")
    os.environ["GODOT_STATE_REFERENCE"] = "/control.json"
    run("bash", "scripts/validate.sh")
    if control == HISTORICAL:
        run(*GODOT, "--script", TRACE, "--", "--source-main")
    else:
        mismatch("res://tests/frame_pacing/baseline_states.json", "--source-main")
    require(digest("/control.json") == control, "Control changed")
    data = Path("/control.json").read_bytes()
    altered = data.replace(b'"flex": "6' if control == HISTORICAL else b'"flex": "3', b'"flex": "4')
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
    args += ["--ro-bind", str(stage), "/project"]
    if role == "candidate":
        demo_args = args.copy()
        demo_args[demo_args.index(str(out))] = str(root / "demo")
        # Use the sealed import before the validator re-imports the project.
        demo(demo_args + binds, root)
        args += ["--ro-bind", str(root / "base/control.json"), "/control.json"]
    args += ["--bind", str(stage / ".godot"), "/project/.godot"]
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
        require(before[Path.cwd() / "assets/production/heroes/individual-sheets-v1/the-sigma/atlas.png"] ==
                "988726a072028ea89f89c2a2a345d0570462669411241c420679ca81e134be67", "Atlas drift")
        try:
            isolate(base, root, "base", engine, before)
            control = digest(root / "base/control.json")
            require(control in (HISTORICAL, CONTROL), "Base recording drift")
            isolate(Path.cwd(), root, "candidate", engine, before)
            require(digest(root / "base/control.json") == control, "Control changed")
        finally:
            require(snapshot() == before, "Input mutation")
            print("Verified unchanged SHA-256 digests for", len(before), "tracked inputs")


if __name__ == "__main__":
    if len(sys.argv) == 1:
        main()
    else:
        inside(*sys.argv[1:])
