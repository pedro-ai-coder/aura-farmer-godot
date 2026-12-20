#!/usr/bin/env bash
# Local review only. Use the existing staging helper to isolate the feature and saves.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-godot}"
[[ "$("$engine" --version)" == 4.7.2.* ]]
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
out="$PWD/build/combat-v2-r2"
mkdir -p "$out"
python3 tests/six_to_seven/review_export.py --stage "$stage/game" --target web --combat
cp tests/passive_vfx_lab/scenario_builds.gd "$stage/game/scripts/review/combat_v2/scenario_builds.gd"
sed -i 's/Combat Review/Combat V2 Review/' "$stage/game/project.godot"
sed -i 's/combat_review/combat_v2_review,combat_review/;s|scripts/review/combat_v2/\*,||;s|include_filter="|include_filter="scripts/review/combat_v2/matrix.json,|' "$stage/game/export_presets.cfg"
for action in --import --export-release; do
    args=()
    if [[ "$action" == --export-release ]]; then args=(Web "$out/index.html"); fi
    "$engine" --headless --path "$stage/game" "$action" "${args[@]}" >"$stage/log" 2>&1 || { tail -60 "$stage/log"; exit 1; }
    if grep -E 'ERROR:|Parse Error:' "$stage/log"; then exit 1; fi
done
cp web/platform.js web/aura.webmanifest "$out/"
cp assets/ui-button-candidates/v1/secondary-normal.png "$out/fullscreen-button.png"
for state in hover focus pressed; do
    cp "assets/ui-button-candidates/v1/secondary-$state.png" "$out/fullscreen-button-$state.png"
done
cp assets/fonts/hero-clash/Archivo.ttf "$out/fullscreen-archivo.ttf"
cp assets/fonts/hero-clash/OFL-Archivo.txt "$out/fullscreen-font-license.txt"
python3 scripts/write_web_build_manifest.py "$out" "$(git rev-parse HEAD)" 4.7.2 index combat_v2_review
python3 tests/six_to_seven/review_export.py --verify "$out/index.pck" --review --combat
python3 - <<'PY'
import sys
sys.path.insert(0, "scripts")
from check_icon_pack import directory
from pathlib import Path
entries = directory(Path("build/combat-v2-r2/index.pck").read_bytes())
for name in ("rules.gdc", "lab.gdc", "matrix.json", "editor.gdc", "accents.gdc", "scenario_builds.gdc"):
    assert "scripts/review/combat_v2/" + name in entries
PY
