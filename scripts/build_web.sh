#!/usr/bin/env bash
set -euo pipefail
# Only this development branch family opts Vercel previews into diagnostics.
# Production and every ordinary local Web export retain the standard preset.
if [[ "${VERCEL_ENV:-}" == "preview" && "${VERCEL_GIT_COMMIT_REF:-}" == perf/m0-mobile-* ]]; then
    PERFORMANCE_REVIEW="${PERFORMANCE_REVIEW:-1}"
fi
# Reproducible Godot Web export for Vercel's standard Linux build image.
# Uses only official Godot 4.7.2 binaries, verified against published SHA-256.
VERSION="4.7.2"
TAG="${VERSION}-stable"
RELEASE="https://github.com/godotengine/godot/releases/download/${TAG}"
ENGINE_FILENAME="Godot_v${TAG}_linux.x86_64.zip"
TEMPLATE_FILENAME="Godot_v${TAG}_export_templates.tpz"
ENGINE_SHA="cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4"
TEMPLATE_SHA="f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
REVIEW_FEATURE=""
REVIEW_ARGS=()
if [[ "${VERCEL_GIT_COMMIT_REF:-}" == "cpk/parity/combat-lab-001" ]]; then
    if [[ "${VERCEL:-}" != 1 || "${VERCEL_ENV:-}" != preview ||
          "${VERCEL_GIT_REPO_OWNER:-}/${VERCEL_GIT_REPO_SLUG:-}" != pedro-ai-coder/aura-farmer-godot ||
          "${ENEMY_ROSTER_REVIEW:-0}" != 0 || "${PERFORMANCE_REVIEW:-0}" != 0 ||
          ! "${VERCEL_GIT_COMMIT_SHA:-}" =~ ^[0-9a-f]{40}$ ||
          "$(sha256sum tests/passive_vfx_lab/{main.tscn,lab.gd,lab_run.gd,candidate_feedback.gd,scenario_builds.gd,qa_recorder.gd,prepare_review_export.py,prepare_web_preview.py} | sha256sum | cut -d' ' -f1)" != e1cb26e948de9c0d43fb7421b9be77150bda3bd001c5e699039c84262f67c516 ||
          ( -e .git && ( "$(git rev-parse HEAD)" != "$VERCEL_GIT_COMMIT_SHA" ||
            "$(git rev-parse HEAD:tests/passive_vfx_lab)" != 90d58b7f75e2da7e14bfbbe20763b8bca42a7fc0 ) ) ]]; then
        echo "ERROR: Unsafe Combat Lab preview context" >&2
        exit 2
    fi
    REVIEW_FEATURE="passive_vfx_lab"
    REVIEW_ARGS+=(--passive-lab)
elif [[ "${ENEMY_ROSTER_REVIEW:-0}" == "1" ]]; then
    if [[ -n "${VERCEL_ENV:-}" && "${VERCEL_ENV:-}" != "preview" ]]; then
        echo "ERROR: Enemy Roster Review requires the Vercel Preview environment." >&2
        exit 2
    fi
    REVIEW_FEATURE="enemy_art_review"
    REVIEW_ARGS+=(--passive-lab)
elif [[ "${VERCEL_ENV:-}" == "preview" && ( "${VERCEL_GIT_COMMIT_REF:-}" == "review/six-to-seven-gameplay-v1" || "${VERCEL_GIT_COMMIT_REF:-}" == "review/six-to-seven-neon-impact-v3" ) ]]; then
    REVIEW_FEATURE="six_to_seven_review"
    REVIEW_ARGS+=(--review)
elif [[ "${VERCEL_ENV:-}" == "preview" && ( "${VERCEL_GIT_COMMIT_REF:-}" == "codex/no-u-counter-pulse" || "${VERCEL_GIT_COMMIT_REF:-}" == "experiment/no-u-reverse-impact-v2" || "${VERCEL_GIT_COMMIT_REF:-}" == "experiment/no-u-reverse-impact-v3" ) ]]; then
    # PR #164 continues on the existing V3 branch; staged review includes proposed V4
    # atlas + renderer and defaults to V4. This gate never runs in production.
    REVIEW_FEATURE="no_u_review"
    REVIEW_ARGS+=(--no-u)
fi
python3 scripts/verify_pixel_vixen.py
python3 scripts/verify_approved_hero_sheets.py
python3 scripts/verify_full_hero_atlases.py
python3 scripts/verify_female_variants.py
python3 scripts/verify_pickup_candidates.py
python3 scripts/verify_weapon_presence.py
BUILD_SHA="${VERCEL_GIT_COMMIT_SHA:-}"
if checkout_sha="$(git rev-parse --verify HEAD 2>/dev/null)"; then
    if [[ -n "$BUILD_SHA" && "$BUILD_SHA" != "$checkout_sha" ]]; then
        echo "ERROR: Build revision $BUILD_SHA differs from checkout $checkout_sha." >&2
        exit 2
    fi
    BUILD_SHA="$checkout_sha"
    untracked_inputs="$(git ls-files --others --exclude-standard -- assets scenes scripts web \
        project.godot export_presets.cfg ':!*.import' ':!*.uid' ':!scripts/__pycache__/**')"
    if ! git diff --quiet HEAD -- || [[ -n "$untracked_inputs" ]]; then
        echo "ERROR: Commit runtime changes before making a revision-stamped Web export." >&2
        exit 2
    fi
fi
if [[ ! "$BUILD_SHA" =~ ^[0-9a-f]{40}$ ]]; then
    echo "ERROR: A full Git SHA is required for the Web export." >&2
    exit 2
fi
EXPORT_BASENAME="game-${BUILD_SHA:0:12}"
rm -rf "$ROOT/build/web"
mkdir -p build/web
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

require_tool() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "ERROR: Missing required build utility $1" >&2
        exit 2
    fi
}
for tool in curl unzip sha256sum grep; do
    require_tool "$tool"
done

fetch_official() {
    local filename="$1" sha="$2"
    echo "Downloading official Godot archive: $filename"
    curl --fail --location --retry 3 --retry-delay 3 --silent --show-error \
        "$RELEASE/$filename" --output "$WORKDIR/$filename"
    (cd "$WORKDIR"; printf '%s  %s\n' "$sha" "$filename" | sha256sum --check --status) || {
        echo "ERROR: Official Godot archive checksum mismatch: $filename" >&2
        exit 3
    }
}
if [[ -n "${GODOT_BIN:-}" && -x "$GODOT_BIN" ]]; then
    GODOT="$GODOT_BIN"
elif command -v godot >/dev/null 2>&1 && godot --version | grep -Eq '^4\.7\.2\.stable(\.|$)'; then
    GODOT="$(command -v godot)"
else
    fetch_official "$ENGINE_FILENAME" "$ENGINE_SHA"
    unzip -q "$WORKDIR/$ENGINE_FILENAME" -d "$WORKDIR/editor"
    GODOT="$(find "$WORKDIR/editor" -type f -name 'Godot_*linux.x86_64' -print -quit)"
    if [[ -z "$GODOT" ]]; then
        echo "ERROR: Official Godot executable not found in archive." >&2
        exit 3
    fi
    chmod +x "$GODOT"
fi

godot_version="$("$GODOT" --version)"
if [[ ! "$godot_version" =~ ^4\.7\.2\.stable(\.|$) ]]; then
    echo "ERROR: Godot 4.7.2 stable required; got $godot_version ($GODOT)." >&2
    exit 2
fi

if [[ "${GODOT_SKIP_TEMPLATE_DOWNLOAD:-0}" != "1" ]]; then
    fetch_official "$TEMPLATE_FILENAME" "$TEMPLATE_SHA"
    VERSION_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${VERSION}.stable"
    mkdir -p "$VERSION_DIR"
    # Extract ONLY Web templates; archive includes all desktop/mobile platforms (~1.2 GB).
    mapfile -t WEB_ENTRIES < <(unzip -Z1 "$WORKDIR/$TEMPLATE_FILENAME" | grep -E '^templates/web.*\.zip$')
    if [[ "${#WEB_ENTRIES[@]}" -eq 0 ]]; then
        echo "ERROR: No official Web templates were found in the export archive." >&2
        exit 4
    fi
    for entry in "${WEB_ENTRIES[@]}"; do
        output="$VERSION_DIR/${entry##*/}"
        echo "Installing Web export template: ${entry##*/}"
        unzip -p "$WORKDIR/$TEMPLATE_FILENAME" "$entry" > "$output"
        test -s "$output"
    done
fi

python3 scripts/sync_approved_assets.py
python3 scripts/promote_approved_icons.py

echo "Godot executable: $GODOT"
"$GODOT" --version
run_godot() {
    local phase="$1"
    shift
    local log_file="$WORKDIR/$phase.log"
    "$GODOT" "$@" 2>&1 | tee "$log_file"
    # Godot may return zero even when scripts cannot load.
    if grep -Eiq 'SCRIPT ERROR:|Parse Error:|(^|[[:space:]])ERROR:|Failed to load|Failed to open' "$log_file"; then
        echo "ERROR: Godot $phase reported errors; refusing to publish a broken export." >&2
        exit 5
    fi
}
EXPORT_ROOT="$ROOT"
EXPORT_PRESET="Web"
python3 scripts/verify_illustrated_enemy_pack.py
if [[ "$REVIEW_FEATURE" == "enemy_art_review" ]]; then
    EXPORT_ROOT="$WORKDIR/$REVIEW_FEATURE"
    mkdir "$EXPORT_ROOT"
    cp -a --reflink=auto assets docs scenes scripts web project.godot export_presets.cfg "$EXPORT_ROOT/"
    python3 tests/passive_vfx_lab/prepare_web_preview.py --prepare "$EXPORT_ROOT" --keep-entrypoint --revision "$BUILD_SHA"
    EXPORT_PRESET="Web Enemy Art Review"
elif [[ "$REVIEW_FEATURE" == passive_vfx_lab ]]; then
    EXPORT_ROOT="$WORKDIR/$REVIEW_FEATURE"
    mkdir "$EXPORT_ROOT"
    cp -a --reflink=auto assets docs scenes scripts web project.godot export_presets.cfg "$EXPORT_ROOT/"
    python3 tests/passive_vfx_lab/prepare_web_preview.py --prepare "$EXPORT_ROOT" --revision "$BUILD_SHA"
    grep -Fxq 'run/main_scene="res://qa/passive_vfx_lab/main.tscn"' "$EXPORT_ROOT/project.godot"
elif [[ -n "$REVIEW_FEATURE" ]]; then
    EXPORT_ROOT="$WORKDIR/$REVIEW_FEATURE"
    python3 tests/six_to_seven/review_export.py --stage "$EXPORT_ROOT" --target web "${REVIEW_ARGS[@]}"
    echo "Exporting gameplay review ($REVIEW_FEATURE)"
fi
run_godot import --headless --path "$EXPORT_ROOT" --import
if [[ "$EXPORT_PRESET" == "Web" && "${PERFORMANCE_REVIEW:-0}" == "1" ]]; then EXPORT_PRESET="Web Performance Review"; fi
run_godot export --headless --path "$EXPORT_ROOT" --export-release "$EXPORT_PRESET" "$ROOT/build/web/$EXPORT_BASENAME.html"
mv "build/web/$EXPORT_BASENAME.html" build/web/index.html
cp web/platform.js web/aura.webmanifest build/web/
# Reuse the exact approved button face and already licensed display font for
# the trusted browser fullscreen action embedded in the Godot settings panel.
# Match the already-integrated candidate secondary family, without promoting art.
cp assets/ui-button-candidates/v1/secondary-normal.png build/web/fullscreen-button.png
for state in hover focus pressed; do
    cp "assets/ui-button-candidates/v1/secondary-$state.png" "build/web/fullscreen-button-$state.png"
done
cp assets/fonts/hero-clash/Archivo.ttf build/web/fullscreen-archivo.ttf
cp assets/fonts/hero-clash/OFL-Archivo.txt build/web/fullscreen-font-license.txt
if [[ "${PERFORMANCE_REVIEW:-0}" == "1" ]]; then cp web/performance.js build/web/; fi
for file in platform.js aura.webmanifest fullscreen-button.png fullscreen-button-hover.png fullscreen-button-focus.png fullscreen-button-pressed.png fullscreen-archivo.ttf fullscreen-font-license.txt index.html "$EXPORT_BASENAME.js" "$EXPORT_BASENAME.wasm" "$EXPORT_BASENAME.pck"; do
    if [[ ! -s "build/web/$file" ]]; then
        echo "ERROR: Web export missing or empty: build/web/$file" >&2
        exit 5
    fi
done
python3 scripts/check_icon_pack.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_typography.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_button_candidates.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_hud_candidates.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_pixel_vixen.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_approved_hero_sheets.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_full_hero_atlases.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_female_variants.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_pickup_candidates.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_weapon_presence.py "build/web/$EXPORT_BASENAME.pck"
python3 scripts/verify_passive_feedback.py "build/web/$EXPORT_BASENAME.pck"
PERFORMANCE_CHECK=()
if [[ "${PERFORMANCE_REVIEW:-0}" == "1" ]]; then PERFORMANCE_CHECK+=(--review); fi
python3 scripts/verify_performance_export.py "build/web/$EXPORT_BASENAME.pck" "${PERFORMANCE_CHECK[@]}"
python3 tests/six_to_seven/review_export.py --verify "build/web/$EXPORT_BASENAME.pck" "${REVIEW_ARGS[@]}"
if [[ "$REVIEW_FEATURE" == "enemy_art_review" ]]; then
    python3 tests/passive_vfx_lab/prepare_web_preview.py --verify "build/web/$EXPORT_BASENAME.pck"
    python3 scripts/verify_illustrated_enemy_pack.py --review "build/web/$EXPORT_BASENAME.pck"
elif [[ "$REVIEW_FEATURE" == passive_vfx_lab ]]; then
    python3 tests/passive_vfx_lab/prepare_web_preview.py --verify "build/web/$EXPORT_BASENAME.pck"
    # Require the Lab entry and exercise the ordinary Garage separately in the same pack.
    sed -e 's|not DirAccess.dir_exists_absolute("res://qa"), "Lab files in ordinary export"|ProjectSettings.get_setting("application/run/main_scene") == "res://qa/passive_vfx_lab/main.tscn", "Wrong Lab entry"|' \
        -e 's|load(ProjectSettings.get_setting("application/run/main_scene"))|load("res://scenes/signal_breaker_garage.tscn")|' \
        tests/check_ordinary_enemy_pack.gd > "$WORKDIR/lab_pack.gd"
    grep -Fq 'Wrong Lab entry' "$WORKDIR/lab_pack.gd"
    run_godot lab-enemies --headless --path "$WORKDIR" --main-pack "$ROOT/build/web/$EXPORT_BASENAME.pck" --script "$WORKDIR/lab_pack.gd"
else
    # Keep the source tree out of res:// so editor-only files cannot satisfy a pack check.
    run_godot ordinary-enemies --headless --path "$WORKDIR" --main-pack "$ROOT/build/web/$EXPORT_BASENAME.pck" --script "$ROOT/tests/check_ordinary_enemy_pack.gd"
fi
python3 scripts/write_web_build_manifest.py build/web "$BUILD_SHA" "$VERSION" "$EXPORT_BASENAME" "$REVIEW_FEATURE"
echo "SUCCESS: Official Godot Web export prepared in build/web"
du -sh build/web
