#!/usr/bin/env bash
set -euo pipefail

# Respect an explicit editor selection. Otherwise discover an installed compatible
# executable instead of blindly preferring a stale 'godot' ahead of 'godot4'.
if [[ -n "${GODOT_BIN:-}" ]]; then
  if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
    echo "ERROR: GODOT_BIN executable not found: $GODOT_BIN" >&2
    exit 2
  fi
  GODOT_BIN="$(command -v "$GODOT_BIN")"
else
  GODOT_BIN=""
  for candidate in godot godot4; do
    if ! command -v "$candidate" >/dev/null 2>&1; then
      continue
    fi
    candidate_bin="$(command -v "$candidate")"
    if candidate_version="$("$candidate_bin" --version 2>/dev/null)"; then
      if [[ "$candidate_version" =~ ^4\.7\.2\.stable(\.|$) ]]; then
        GODOT_BIN="$candidate_bin"
        break
      fi
    fi
  done
  if [[ -z "$GODOT_BIN" ]]; then
    echo "ERROR: No Godot 4.7.2 stable executable found in PATH (godot or godot4)." >&2
    exit 2
  fi
fi

godot_version="$("$GODOT_BIN" --version)"
if [[ ! "$godot_version" =~ ^4\.7\.2\.stable(\.|$) ]]; then
  echo "ERROR: Godot 4.7.2 stable required; got $godot_version ($GODOT_BIN)." >&2
  exit 2
fi
echo "Godot version: $godot_version"

cd "$(dirname "$0")/.."

# Fast, engine-independent regression for toolchain selection.
python3 -m unittest discover -s tests -p test_godot_version_guard.py

# Godot can return 0 while outputting script/resource errors.
log_dir="$(mktemp -d)"
trap 'rm -rf "$log_dir"' EXIT

run_check() {
  local phase="$1"
  shift
  local log_file="$log_dir/$phase.log"

  echo "Validating Godot phase: $phase"
  local limit="30s"
  if [[ "$phase" == "import" || "$phase" == "continuous-run" ]]; then limit="120s"; fi
  if timeout "$limit" "$GODOT_BIN" "$@" 2>&1 | tee "$log_file"; then
    :
  else
    echo "ERROR: Godot $phase process failed." >&2
    return 1
  fi

  if grep -Eiq 'SCRIPT ERROR:|Parse Error:|(^|[[:space:]])ERROR:|Failed to load|Failed to open' "$log_file"; then
    echo "ERROR: Godot $phase reported parsing/loading/runtime errors." >&2
    return 1
  fi
}

bash -n scripts/build_web.sh
# Asset package must be self-contained before any gameplay or export validation.
python3 scripts/sync_approved_assets.py
python3 scripts/verify_approved_hero_sheets.py
python3 scripts/verify_full_hero_atlases.py
node tests/test_web_platform.cjs
node tests/test_performance_web.cjs
python3 scripts/promote_approved_icons.py
python3 scripts/verify_clean_cut_art.py
python3 scripts/verify_typography.py
python3 -m unittest discover -s tests -p test_icon_pipeline.py
run_check import --headless --path . --import
run_check mobile-layout --headless --path . --script res://tests/test_mobile_layout.gd
run_check card-keyboard --headless --path . --script res://tests/test_card_keyboard.gd
run_check spotlight-secondary --headless --path . --script res://tests/test_spotlight_secondary.gd
run_check spotlight-hud --headless --path . --script res://tests/test_spotlight_hud.gd
run_check spotlight-navigation --headless --path . --script res://tests/test_spotlight_navigation.gd
run_check spotlight-theme --headless --path . --script res://tests/test_spotlight_theme.gd
run_check arcade-ui --headless --path . --script res://tests/test_arcade_ui.gd
run_check enemy-navigation --headless --path . --script res://tests/test_enemy_navigation.gd
run_check seeded-rng --headless --path . --script res://tests/test_phaser_rng.gd
run_check hero-animation --headless --path . --script res://tests/test_hero_animation.gd
run_check cpk-design-system --headless --path . --script res://tests/test_cpk_design_system.gd
run_check hero-entrance --headless --path . --script res://tests/test_hero_entrance.gd
run_check signal-breaker-garage --headless --path . --script res://tests/test_signal_breaker_garage.gd
run_check neon-frontend --headless --path . --script res://tests/test_neon_frontend.gd
run_check neon-menu-journey --headless --path . --script res://tests/test_neon_menu_journey.gd
run_check cpk-branding --headless --path . --script res://tests/test_cpk_branding.gd
python3 scripts/verify_cpk_garage_assets.py
run_check animation-fluency --headless --path . --script res://tests/test_animation_fluency.gd
run_check combat-audio --headless --path . --script res://tests/test_combat_audio.gd
run_check approved-individual-hero-sheets --headless --path . --script res://tests/test_approved_individual_hero_sheets.gd
run_check recovery --headless --path . --script res://tests/test_recovery.gd
run_check survival-review-policy --headless --path . --script res://tests/test_survival_review_policy.gd
run_check camera-cover --headless --path . --script res://tests/test_camera_cover.gd
run_check continuous-run --headless --path . --script res://tests/test_continuous_run.gd
run_check run-acceptance --headless --path . --script res://tests/test_run_acceptance.gd
run_check menu-flow --headless --path . --script res://tests/test_menu_flow.gd
run_check signature-flex --headless --path . --script res://tests/test_signature_flex.gd
run_check hero-combat --headless --path . --script res://tests/test_hero_combat.gd
run_check run-clock --headless --path . --script res://tests/test_run_clock.gd
run_check run-progression --headless --path . --script res://tests/test_run_progression.gd
run_check profile-store --headless --path . --script res://tests/test_profile_store.gd
run_check contracts --headless --path . --script res://tests/test_game_rules.gd
run_check catalog --headless --path . --script res://tests/test_solo_offer_rules.gd
run_check legendary --headless --path . --script res://tests/test_legendary_offer.gd
run_check boss-lifecycle --headless --path . --script res://tests/test_boss_lifecycle.gd
run_check enemy-windows --headless --path . --script res://tests/test_enemy_windows.gd
run_check ranged-sources --headless --path . --script res://tests/test_ranged_sources.gd
run_check bestiary --headless --path . --script res://tests/test_enemy_patterns.gd
run_check ruin-alley --headless --path . --script res://tests/test_solo_world_rules.gd
run_check passive-effects --headless --path . --script res://tests/test_passive_effects.gd
run_check approved-icon-batch --headless --path . --script res://tests/test_approved_icon_batch.gd
run_check icon-registry --headless --path . --script res://tests/test_icon_registry.gd
run_check approved-art --headless --path . --script res://tests/test_approved_visuals.gd
run_check combat-feedback --headless --path . --script res://tests/test_combat_feedback.gd
run_check clean-cut-typography --headless --path . --script res://tests/test_clean_cut_typography.gd
run_check hero-clash-ui-candidate --headless --path . --script res://tests/test_hero_clash_ui.gd
run_check weapon-vfx --headless --path . --script res://tests/test_weapon_visuals.gd
run_check legendary-combat --headless --path . --script res://tests/test_legendary_combat.gd
run_check weapon-timing --headless --path . --script res://tests/test_weapon_timing.gd
run_check player-projectiles --headless --path . --script res://tests/test_player_projectiles.gd
run_check mobile-touch --headless --path . --script res://tests/test_mobile_joystick.gd
run_check flex-readability --headless --path . --script res://tests/test_flex_readability.gd
run_check playable --headless --path . --script res://tests/test_playable_slice.gd
run_check scene --headless --path . --quit-after 10

run_check approved-clean-cut-runtime --headless --path . --script res://tests/test_clean_cut_runtime.gd
run_check clean-cut-pointer-input --headless --path . --script res://tests/test_clean_cut_pointer_input.gd
run_check clean-cut-secondary-input --headless --path . --script res://tests/test_clean_cut_secondary_input.gd
run_check m0-ui-creator-feedback --headless --path . --script res://tests/test_m0_interface_fixes.gd
run_check hero-clash-button-motion --headless --path . --script res://tests/test_hero_clash_button_motion.gd
run_check clean-cut-deferred-legendary --headless --path . --script res://tests/test_clean_cut_deferred_legendary.gd
run_check candidate-bindings --headless --path . --script res://tests/review_clean_cut_candidates.gd -- user://clean-cut-review --check
run_check candidate-navigation --headless --path . --script res://tests/test_clean_cut_review.gd

echo "PASS: Godot import, GDD rule contracts, and main scene smoke test."

run_check hero-clash-review --headless --path . --script res://tests/review_hero_clash/test_review.gd

python3 scripts/verify_button_candidates.py
run_check button-art-components --headless --path . --script res://tests/button_art/test_components.gd

run_check navigation-recovery --headless --path . --script res://tests/recovery_m01/test_navigation_stress.gd
run_check layout-recovery --headless --path . --script res://tests/recovery_m01/test_layout.gd

run_check mobile-fluency --headless --path . --script res://tests/mobile_fluency/test_drag.gd

python3 scripts/verify_hud_candidates.py
run_check hud-v2 --headless --path . --script res://tests/hud_v2/test_hud.gd
python3 scripts/verify_illustrated_enemy_pack.py
run_check enemy-presentation --headless --path . --script res://tests/hud_v2/test_enemy_presentation.gd
run_check enemy-review --headless --path . --script res://tests/hud_v2/test_enemy_presentation.gd -- --illustrated-enemies --enemy-v2-review
run_check enemy-v2-lab --headless --path . --script res://tests/test_enemy_v2.gd -- --enemy-v2-review
run_check ui-cohesion --headless --path . --script res://tests/ui_cohesion/test_cohesion.gd
run_check ui-final-polish --headless --path . --script res://tests/ui_final_polish/test_polish.gd
run_check threat-indicator --headless --path . --script res://tests/threat_indicator/test_indicator.gd
run_check m0-final-flows --headless --path . --script res://tests/m0_final/test_flow.gd

run_check frame-pacing-probe --headless --path . --script res://tests/frame_pacing/test_probe.gd
run_check frame-pacing-geometry --headless --path . --script res://tests/frame_pacing/test_geometry.gd
state_reference_args=(--source-main)
if [[ -n "${GODOT_STATE_REFERENCE:-}" ]]; then
  state_reference_args=(--expected "$GODOT_STATE_REFERENCE")
fi
run_check frame-pacing-state --headless --path . --script res://tests/frame_pacing/state_trace.gd -- "${state_reference_args[@]}"
run_check reconciled-floor-geometry --headless --path . --script res://tests/main_reconciliation/test_geometry.gd
run_check appearance-result-identity --headless --path . --script res://tests/test_appearance_result_identity.gd
python3 -m unittest discover -s tests -p test_pixel_vixen_pack.py
python3 scripts/verify_pixel_vixen.py
run_check hero-appearance-selection --headless --path . --script res://tests/test_hero_appearance_selection.gd
run_check pixel-vixen-appearance --headless --path . --script res://tests/test_pixel_vixen_animation.gd
run_check pixel-vixen-approved-cpk-atlas --headless --path . --script res://tests/test_pixel_vixen_cpk_art_gate.gd

python3 scripts/verify_female_variants.py
python3 -m unittest discover -s tests -p test_female_variants_pack.py
run_check female-roster --headless --path . --script res://tests/test_female_roster.gd

python3 scripts/verify_pickup_candidates.py
python3 -m unittest discover -s tests -p test_pickup_pack.py
run_check pickup-refresh --headless --path . --script res://tests/pickup_refresh/test_pickups.gd

python3 scripts/verify_weapon_presence.py
python3 -m unittest discover -s tests -p test_weapon_presence_pack.py
run_check weapon-presence-events --headless --path . --script res://tests/weapon_presence/test_contract.gd
run_check weapon-presence-parity --headless --path . --script res://tests/weapon_presence/test_parity.gd

# Regression: creator-approved Six to Seven V3 is active in ordinary runs.
run_check six-to-seven-production --headless --path . --script res://tests/six_to_seven/test_integration.gd -- v3
run_check six-to-seven-lab --headless --path . --script res://tests/passive_vfx_lab/test_lab.gd
run_check passive-feedback-events --headless --path . --script res://tests/passive_feedback/test_contract.gd
run_check passive-feedback-parity --headless --path . --script res://tests/passive_feedback/test_parity.gd
run_check passive-feedback-layout --headless --path . --script res://tests/passive_feedback/test_layout.gd
python3 scripts/verify_passive_feedback.py

run_check no-u-production --headless --path . --script res://tests/no_u/test_production.gd
run_check no-u-boundaries --headless --path . --script res://tests/no_u/test_production_boundaries.gd
