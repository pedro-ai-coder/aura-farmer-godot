# Runtime scripts

**Context tier:** deep. **Scope:** `scripts/`.

## Purpose

Godot gameplay, presentation, persistence and build/validation helpers. This navigation document cannot approve or supersede gameplay or art. The operational design authority is GDD V3 and the creator decision register, with canonical approval provenance in `clutchpunks-canon`.

## Key files

- `./hero_entrance.gd` directs the M0.1 candidate before run initialization. `./entrance_choreography.gd`, `./entrance_cast.gd` and `./entrance_stage.gd` own the camera, approved pose playback and arena staging. The normal Solo start owns the gameplay handoff and Retry.

- `./solo_run.gd` â€” active solo-run controller and module integration point.
- `./neon_menu_backdrop.gd` with `clean_cut_skin.gd` / `clean_cut_secondary.gd` — eleven secondary/choice menus reuse Neon tokens and native input owners; bounded entry rails, reduced motion, fitted actions, dark save editor and cached responsive layouts. Gameplay HUD art and simulation remain separate.
- `./cpk_design_system.gd` â€” shared native CPK Theme and reusable button/card/panel/label helpers; candidate presentation, no gameplay ownership.
- `./signal_breaker_garage.gd` / `./garage_environment.gd` â€” separate application entrance, six approved identities, real Solo/Settings handoff, layered candidate environment; retains the existing Solo controller as gameplay/save authority.
- `./game_rules.gd` â€” foundational limits; not the full approved gameplay catalog.
- `./solo_clock.gd` â€” run clock.
- `./solo_offer_rules.gd` â€” offers and legal choices.
- `./solo_enemy_rules.gd` â€” enemy rules and selection.
- `./solo_world_rules.gd` â€” world rules.
- `./solo_maps.gd` and `./enemy_navigation.gd` define V4.1 candidate footprints and cover steering in obstacle space. Existing circular covers remain supported.
- `./map_select.gd` and `./solo_run.gd` use the same review-only Ruin Alley V3 plate and crate sprite from `./solo_maps.gd`. Crate anchors and collision remain owned by the existing world rules and actor draw path.
- `./msg_factory_presentation.gd` and `./msg_factory_plate.gdshader` apply proposed press, terminal, cover and pavement effects using the existing active run clock and reduced-motion setting.
- `./review/no_u_scenario.gd` and `./vfx/no_u_counter_pulse.gd` provide the opt-in No U review. Solo emits separate effective HP losses and weaken applications. The renderer tracks those exact applications against live enemy state and active run time. The ordinary pack excludes both review resources.
- `./solo_passive_rules.gd` â€” passive gameplay rules.
- `./solo_run.gd` exposes resolved Six to Seven burst results to optional read-only observers. The opt-in map picker selects the unchanged V2 renderer or the proposed V3 Neon Impact renderer. Both use the active combat clock and resolved positions. Ordinary exports include the approved V3 Neon Impact renderer with no QA picker controls; the opt-in V2/V3 review preset remains isolated.
- `./phaser_rng.gd` â€” deterministic Phaser-compatible Mulberry32 sequence.
- `./profile_store.gd` â€” versioned profile and legacy-save compatibility.
- `./approved_visuals.gd` â€” visual resource binding.
- `./hero_animation.gd` â€” hero animation logic.
- `./combat_audio.gd` â€” original short PCM SFX, eight bounded priority voices, actual emission/contact/Flex/threat observers, modal pause and existing Master settings; no gameplay RNG or external service. Ordinary headless checks disable playback; the focused audio test explicitly exercises the mixer.
- `./full_hero_atlases.gd` â€” authored 64-frame atlas playback: eight movement directions, front/back idle/attack/hurt, Flex and defeat; replaces provisional pose transforms.
- `./full_hero_atlases.gd` composes distance-driven legs during attack/Flex for all six identities, with per-identity seams after creator approval of the Cool Kid pilot/expansion (2026-11-15). Source pixels remain immutable. Released Sigma body poses exclude baked airborne caps; historical atlas inspection is lazy in `approved_visuals.gd`.
- `./prepare_full_hero_atlases.py` / `./verify_full_hero_atlases.py` â€” transparent-frame packing and structural file checks; original generated sheets/prompts stay versioned.
- `./approved_hero_sheets.gd` â€” cached playback of the six creator-approved individual-sheet identities; presentation only, no reflected CPK lettering.
- `./import_approved_hero_sheets.py` / `./verify_approved_hero_sheets.py` â€” deterministic original-pixel extraction and source/export hash gates.
- `./web_platform.gd` â€” Godot-facing browser adapter.
- `./validate.sh` â€” validation orchestrator.
- `./build_web.sh` â€” Web build/export procedure.

## Architecture and flow

The live `scenes/main.tscn` root attaches `solo_run.gd`, which preloads clock, rules, RNG, profile, visual and platform helpers. `scenes/player.tscn` separately attaches `player.gd`. Do not assume all available scenes are instantiated by the live main scene.

Some content in `docs/ARCHITECTURE.md` describes an early bootstrap and future target layout; do not treat those future `scripts/domain/` or `scripts/simulation/` paths as implemented.

## Invariants and impact

- Preserve GDD V3 gameplay contracts, stable hero/weapon/passive IDs, slot constraints, run timing, offers and balance unless explicitly approved. Verify rules against canon, not runtime defaults alone.
- RNG seed, state and draw order in `phaser_rng.gd` must remain deterministic. Rendering and visual motion must not advance gameplay RNG.
- `profile_store.gd` maintains v2 profile handling and compatibility with legacy storage; do not silently change save keys, migrations or schema.
- Visuals and art bindings must not change collisions, hit outcomes or simulation. Approved-art manifests and hashes control provenance; runtime use is not artistic approval.
- For cross-cutting changes inspect calling modules, scenes, target platforms and focused regression tests before changing interfaces.

## Relevant checks

Commands identified in source, **not run by this context change**. Run from repository root with required tooling:

```sh
godot --headless --path . --script res://tests/test_phaser_rng.gd
godot --headless --path . --script res://tests/test_playable_slice.gd
bash scripts/validate.sh
```

`validate.sh` invokes asset verification/synchronization and several suites; inspect prerequisites and possible side effects before running it. Evidence must include exact SHA, commands, seed/scenario where relevant, platform and real outcomes.

## Related contexts

[Scenes](../scenes/CONTEXT.md) describe entry points; [Tests](../tests/CONTEXT.md) cover contracts; [Web](../web/CONTEXT.md) covers the browser adapter; [Assets](../assets/CONTEXT.md) covers art provenance.

- `review/no_u_reverse_scenario.gd` and `vfx/no_u_reverse_impact.gd` provide experimental A/B/C fixtures, HP-loss retaliation and bounded VFX; ordinary exports exclude review resources.

- V3 adds `vfx/no_u_reverse_impact_v3.gd`: read-only resolved lethal classification, 50 ms compression, irregular scissor ribbons, bounded tails, broken-attack badges and expiration; V2 renderer and V1 remain byte-identical. Review-only audio uses the existing bounded mixer. No combat-rule change.

- `build_web.sh` explicitly enables `no_u_review` for the `experiment/no-u-reverse-impact-v3` branch only when VERCEL_ENV is preview; production and unrelated branches retain ordinary exports.

- PR #164 V4 adds a proposed four-cell painted atlas renderer, default D treatment, reactive inspection/readiness and richer existing-mixer cue. Gameplay resolver values remain unchanged; the existing experimental V3 branch preview gate stages V4 explicitly via review_export.py.

- `./big_hater_presentation.gd` uses the active run clock for the entrance and the existing finish clock for the results reveal. `combat_audio.gd` plays the candidate cues through the existing audio preferences and modal lifecycle.

- Wave music streams start at the beginning of their authored loop on Web. The Godot Sample position can exceed one loop. Native playback keeps the position-based handoff.

- Ordinary gameplay binds the approved roster through `review/illustrated_enemy_art.gd`. The gallery, F8 comparison and historical `review/enemy_v2.gd` Lab remain opt-in QA features.

The [Combat Review adapter](review/combat_v1/signature.gd) reads resolved Solo events. The [Lab](review/combat_v1/lab.gd) uses the map screen and an isolated profile. Only the exact M0.4 Vercel Preview branch or explicit editor argument enables these candidates. See [review instructions](../docs/COMBAT_IDENTITY_V1.md).
