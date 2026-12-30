"""Advisory only. Run this trusted copy from Game with an exact candidate SHA.

No phase is executed or waived. The full validator and independent risk review
remain mandatory. Re-review consumers and re-pin before changing the base.
"""
import argparse
import hashlib
import json
import re
import subprocess

BASE = "255f35bd2d86d29522358423aac971558599056c"
VALIDATOR = "68473ef3500d0dc3d00bc3373cecbcd2d08bb08ba8d7e55ccbb1c619b06c09b9"
DOC = "docs/ARCHITECTURE.md"
BUTTON = "scripts/hero_clash_button_feedback.gd"
COLOR = re.compile(rb'(?m)^(const (?:INK|GOLD) := Color\(")[0-9a-fA-F]{6}("\))$')

# One reviewed leaf only. Button feedback reaches CleanCutSkin and Solo menus.
# Retain UI, presentation, Garage, Web/input and performance paths together.
GROUPS = {
    "common": "import scene playable contracts",
    "ui": "mobile-layout card-keyboard spotlight-secondary spotlight-hud spotlight-navigation spotlight-theme arcade-ui cpk-design-system menu-flow mobile-touch clean-cut-pointer-input clean-cut-secondary-input m0-ui-creator-feedback clean-cut-deferred-legendary candidate-bindings candidate-navigation button-art-components navigation-recovery layout-recovery hud-v2 ui-cohesion ui-final-polish threat-indicator m0-final-flows",
    "garage": "hero-entrance signal-breaker-garage neon-frontend neon-menu-journey cpk-branding hero-appearance-selection appearance-result-identity",
    "presentation": "hero-animation animation-fluency combat-audio approved-individual-hero-sheets approved-icon-batch icon-registry approved-art combat-feedback clean-cut-typography hero-clash-ui-candidate weapon-vfx flex-readability approved-clean-cut-runtime hero-clash-button-motion enemy-presentation pixel-vixen-appearance pixel-vixen-approved-cpk-atlas female-roster pickup-refresh weapon-presence-events weapon-presence-parity six-to-seven-production passive-feedback-events passive-feedback-parity passive-feedback-layout no-u-production no-u-boundaries",
    "web": "mobile-fluency",
    "performance": "frame-pacing-probe frame-pacing-geometry frame-pacing-state",
    "simulation": "enemy-navigation seeded-rng recovery camera-cover continuous-run run-acceptance signature-flex hero-combat run-clock run-progression profile-store catalog legendary boss-lifecycle enemy-windows ranged-sources bestiary ruin-alley passive-effects legendary-combat weapon-timing player-projectiles reconciled-floor-geometry",
    "labs": "survival-review-policy hero-clash-review enemy-review enemy-v2-lab six-to-seven-lab",
}
REQUIRES = {"presentation": ("ui", "performance"), "ui": ("garage", "web")}


def git(*args):
    return subprocess.check_output(["git", "--no-replace-objects", *args])


def classify(head):
    # Only same-mode regular file modifications can qualify. Never trust a
    # supplied path list, rename similarity, labels or a candidate manifest.
    diff = git("diff", "--no-ext-diff", "--no-renames", "--raw", "-z", BASE, head)
    for path in (DOC, BUTTON):
        fields = diff.split(b"\0")
        if len(fields) != 3 or fields[1] != path.encode():
            continue
        if not fields[0].startswith(b":100644 100644 ") or not fields[0].endswith(b" M"):
            break
        before, after = (git("show", rev + ":" + path) for rev in (BASE, head))
        if path == DOC and after.strip() and b"\0" not in after:
            after.decode("utf-8")
            git("diff", "--check", BASE, head)
            return "static", "Architecture prose only. UTF-8 and whitespace checked. Review links and accuracy."
        if path == BUTTON and COLOR.sub(rb"\1\2", before) == COLOR.sub(rb"\1\2", after):
            return "focused", "Only INK/GOLD RGB literals changed. No simulation or lab logic delta. Review contrast, labs and rendering."
    return "full", "Outside the reviewed single-file leaf cases or no delta."


def plan(head):
    if not re.fullmatch("[0-9a-f]{40}", head) or git("cat-file", "-t", head) != b"commit\n":
        raise ValueError("Exact commit required")
    script = git("show", BASE + ":scripts/validate.sh")
    phases = re.findall(r"^run_check (\S+)", script.decode(), re.M)
    mapped = [p for group in GROUPS.values() for p in group.split()]
    mode, reason = classify(head)
    if (hashlib.sha256(script).hexdigest() != VALIDATOR or len(phases) != 94
            or sorted(mapped) != sorted(phases) or len(set(mapped)) != 94):
        mode, reason = "full", "Validator or group inventory drift"
    groups = set(GROUPS)
    if mode == "static":
        groups.clear()
    elif mode == "focused":
        groups = {"common", "presentation"}
        pending = list(groups)
        while pending:
            for dep in REQUIRES.get(pending.pop(), ()):
                if dep not in groups:
                    groups.add(dep)
                    pending.append(dep)
        if groups != {"common", "presentation", "ui", "garage", "web", "performance"}:
            mode, reason, groups = "full", "Dependency mapping drift", set(GROUPS)
    keep = {p for group in groups for p in GROUPS[group].split()}
    return dict(advisory=True, required_now="full", base=BASE, head=head,
                trees=[git("rev-parse", rev + "^{tree}").decode().strip() for rev in (BASE, head)],
                paths=git("diff", "--name-only", "--no-renames", "-z", BASE, head).decode().split("\0")[:-1],
                proposed=mode, reason=reason, groups=sorted(groups),
                phases=[p for p in phases if mode == "full" or p in keep],
                obligations="Keep all non-phase guards for runtime. Independent risk and M0 review can only expand coverage.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("head")
    print(json.dumps(plan(parser.parse_args().head), indent=2))
