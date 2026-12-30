"""Run from Game with python3 -B -m unittest discover -s tests -p test_qa_impact.py."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import qa_impact as impact


class Impact(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        objects = Path(impact.git("rev-parse", "--git-path", "objects").decode().strip()).resolve()
        env = patch.dict(os.environ, GIT_INDEX_FILE=str(root / "index"),
                         GIT_OBJECT_DIRECTORY=str(root), GIT_ALTERNATE_OBJECT_DIRECTORIES=str(objects),
                         GIT_AUTHOR_NAME="Fixture", GIT_COMMITTER_NAME="Fixture",
                         GIT_AUTHOR_EMAIL="fixture@example.invalid", GIT_COMMITTER_EMAIL="fixture@example.invalid")
        env.start()
        self.addCleanup(env.stop)

    def fixture(self, changes):
        impact.git("read-tree", impact.BASE)
        for name, data in changes.items():
            blob = subprocess.check_output(["git", "hash-object", "-w", "--stdin"], input=data).decode().strip()
            impact.git("update-index", "--add", "--cacheinfo", "100644", blob, name)
        tree = impact.git("write-tree").decode().strip()
        return impact.git("commit-tree", tree, "-p", impact.BASE, "-m", "fixture").decode().strip()

    def route(self, changes):
        sha = self.fixture(changes)
        result = subprocess.check_output([sys.executable, "-I", "scripts/qa_impact.py", sha])
        plan = json.loads(result)
        self.assertEqual(plan["required_now"], "full")
        return plan

    def test_static_and_focus(self):
        self.assertEqual(self.route({impact.DOC: b"# Architecture\n"})["proposed"], "static")
        source = impact.git("show", impact.BASE + ":" + impact.BUTTON)
        color = source.replace(b"13233a", b"112233")
        plan = self.route({impact.BUTTON: color})
        self.assertEqual(plan["proposed"], "focused")
        self.assertTrue({"scene", "hero-clash-button-motion", "hero-entrance",
                         "mobile-fluency", "frame-pacing-state"} <= set(plan["phases"]))
        self.assertEqual(self.route({impact.BUTTON: color + b"var changed = true\n"})["proposed"], "full")
        self.assertEqual(self.route({impact.BUTTON: color, impact.DOC: b"doc"})["proposed"], "full")

    def test_full_preserves_order(self):
        phases = [line.split()[1] for line in Path("scripts/validate.sh").read_text().splitlines()
                  if line.startswith("run_check ")]
        self.assertEqual(len(phases), 94)
        sim = impact.git("show", impact.BASE + ":scripts/solo_run.gd")
        altered = sim.replace(b"run_time += dt", b"run_time += 2.0 * dt")
        self.assertNotEqual(sim, altered)
        for path in ("unknown", "scripts/clean_cut_skin.gd", "scripts/arcade_theme.gd",
                     "scripts/validate.sh", "scripts/qa_impact.py", ".github/workflows/godot-ci.yml",
                     "tests/test_run_clock.gd", "tests/frame_pacing/baseline_states.json", "scripts/solo_run.gd"):
            with self.subTest(path=path):
                plan = self.route({path: altered if path == "scripts/solo_run.gd" else b"changed"})
                self.assertEqual(plan["proposed"], "full")
                self.assertEqual(plan["phases"], phases)

    def test_reject_override_and_bad_dependency(self):
        result = subprocess.run([sys.executable, "-I", "scripts/qa_impact.py", impact.BASE,
                                 "--skip", "run-clock"], capture_output=True)
        self.assertEqual(result.returncode, 2)
        source = impact.git("show", impact.BASE + ":" + impact.BUTTON)
        head = self.fixture({impact.BUTTON: source.replace(b"13233a", b"112233")})
        for deps in ((), ("unknown",)):
            with patch.dict(impact.REQUIRES, ui=deps):
                self.assertEqual(impact.plan(head)["proposed"], "full")

    def test_missing_mapping(self):
        head = self.fixture({impact.DOC: b"Documentation"})
        with patch.dict(impact.GROUPS, labs=""):
            self.assertEqual(impact.plan(head)["proposed"], "full")

    def test_rgb_shape(self):
        source = impact.git("show", impact.BASE + ":" + impact.BUTTON)
        for rgb in (b"13233a", b"f8c45f"):
            line = next(row for row in source.splitlines(True) if rgb in row)
            for replacement in (b"", line * 2, line.replace(rgb, b""),
                                line.replace(rgb, b"abcdef0"), line.replace(rgb, b"abcdeG")):
                bad = source.replace(line, replacement)
                with self.subTest(replacement=replacement):
                    self.assertFalse(impact.palette_only(bad, source))
                    self.assertEqual(self.route({impact.BUTTON: bad})["proposed"], "full")

    def test_exact_partition(self):
        phases = [line.split()[1] for line in Path("scripts/validate.sh").read_text().splitlines()
                  if line.startswith("run_check ")]
        simulation = "enemy-navigation seeded-rng recovery camera-cover continuous-run run-acceptance signature-flex hero-combat run-clock run-progression profile-store catalog legendary boss-lifecycle enemy-windows ranged-sources bestiary ruin-alley passive-effects legendary-combat weapon-timing player-projectiles reconciled-floor-geometry".split()
        source = impact.git("show", impact.BASE + ":" + impact.BUTTON)
        color = source.replace(b"13233a", b"112233").replace(b"f8c45f", b"abcdef")
        for change, omitted in (({impact.DOC: b"doc"}, phases), ({impact.BUTTON: color}, simulation),
                                ({"unknown": b"new"}, [])):
            plan = self.route(change)
            self.assertEqual(plan["phases"], [p for p in phases if p not in omitted])
            self.assertEqual(plan["omitted"], [p for p in phases if p in omitted])
