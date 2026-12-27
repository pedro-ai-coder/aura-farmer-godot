# Combat Identity V1 • CPK-M04-COMBAT-IDENTITY-OVERNIGHT-001

**Candidate for private review only.** Game base `f40e6b861b1646cdae7fc51a8b435513b8787521`, Canon `7c0165694ffe5d5355c16109e30323f1e43a84b7`, bounded V4.0 inheriting V3 §§5.5–5.7. No release or art approval. Production presets omit the Lab, review scripts and both art folders. Closing the branch and discarding the Preview rolls back this experiment.

## Play

Sign in to the protected Preview. Choose any Garage identity, Play, then a map. **Start Run** uses the candidate without fixtures, including after Skip. **Combat Lab / Review** applies only the selected legal role weapon and passive preset. Cycle Gear, Passive, Normal/Dense and Candidate/Baseline before entering. The selected weapon replaces the starter only in this fixture. Combo uses W Squad, Aura Goes Viral and Six → Seven with the two role passives. For tanks these are Big Chad and So Back.

Press E or Space or tap the dial. Stay still initially, or use M for mouse aim. R resets, C restarts with the other presentation, U toggles sound, T toggles Reduced Motion and F returns to setup. P pauses. The five Lab buttons also work by touch. Exit via pause to change hero. Lab settings and results are discarded. Ordinary settings and progression keep their normal semantics.

- Sigma and Pixel Vixen use No Cap for three qualifying activations. Try Ratio Blaster for faster confirmation. Brainrot Feed alone may run out of time.
- Cool Kid and Byte Baddie show attempted beats and landed beats separately. Aim away to test misses. Melee Combo shows Cook buildup and allows effective Homie healing.
- Alpha Chad and Block Queen show the bonus percentage from Flex absorption. The first slam is immediate. Later windups precede scheduled strikes. The shield border disappears when depleted.
- Absolute Cinema accents actual Flex-enhanced weapon emissions. W Squad follows its own six-second expiry. For the comeback or last stand select the individual passive. Big Chad and Wi-Fi start near their first normal deadline. Test No Cap Streak through five activations.
- The Lab uses seeded Solo simulation, stationary high-HP targets and controlled incoming damage at 1.36s for threshold, No U or tank setups and 3.26s for tanks. Combat, hit checks, healing, absorption, timers and manual Flex remain live. Press Flex immediately after reset to observe shield absorption. This fixture does not establish survival balance.

## Evidence and boundaries

[Manifest](../assets/experimental/combat-v1/manifest.json) pins candidate art and scripts. Five PNGs and profiles derive from Game #166 at the pinned revision. The adapter limits Cinema to enhanced weapon activity and separates shield disappearance from real healing. Six → Seven V3 and No U V4 retain their resolvers and art. Runtime primary activation counting, shield support scaling and nearest-eligible lock selection are preserved, including existing ambiguous interactions identified by the passive audit. Animation uses existing atlas cells, keyed transforms, vector drawings and calculated trails. Original PCM uses the existing eight voices and master bus. No extra simulation clock, RNG, damage, score, upgrade or save fields.

Run after the standard asset sync with Godot 4.7.2. Use a graphical session for PNG captures.

```sh
godot --headless --import
godot --headless --script tests/test_combat_identity.gd
godot --headless --script tests/test_combat_identity.gd -- --combat-review
godot --audio-driver Dummy --script tests/test_combat_identity.gd -- --combat-review --capture /absolute/output
VERCEL_ENV=preview VERCEL_GIT_COMMIT_REF=feat/m0-4-combat-identity-v1 bash scripts/build_web.sh
```

The existing review staging script accepts `--combat --target windows` for local Windows export. Web review uses the existing Garage and a separate review project name. Ordinary exports retain the original project name. Do not promote this Preview.
