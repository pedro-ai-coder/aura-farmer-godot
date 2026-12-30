# Level Zero local experiment

Use a disposable checkout and fresh private HOME and XDG directories. Godot 4.7.2.
The demo scene opts into the current Garage, MSG Factory and entrance. The normal
entry and all export presets remain unchanged. Do not deploy this test scene.

Stage the existing experimental artwork from the locally available #115 object
in this checkout only. Never substitute a different image.

```bash
set -eu
git show 7b0bf708f33f4a5a601e514a1164e714838f39a3:assets/experimental/level_zero/big_hater_imitation_candidate.png > tests/level_zero/imitation.png
echo "7510fb0805f8ec9afa2ce1148a6ca50e2bb996bbc721bc6a6c4a90d68ae67fcb  tests/level_zero/imitation.png" | sha256sum -c -
godot --headless --path . --import
godot --path . res://tests/level_zero/demo.tscn
```

Use the existing identity selection and LEVEL ZERO button. The three phases
and imitation values come from bd32e9cc0a429f92b7ac8d2e55e1b78068a060a5.
Only the stage and delivery context have changed. This does not establish balance.

For controlled outcomes, first seed a disposable normal profile by completing a
Solo run in the same isolated root. Run
`godot --headless --path . --script res://tests/level_zero/test_demo.gd`.
This scenario manipulates the clock, clears a choice pause and forces lethal damage.

For a legal-input attempt use
`godot --headless --fixed-fps 30 --path . --script res://tests/level_zero/replay.gd`.
Append `-- 1` or `-- 2` for the other original kits. Movement cycles every 1.5
active seconds. The policy requests the first choice and uses Flex when ready.
Net HP drops exclude simultaneous healing and mitigation. The digest covers
pre-boss playing frames only. The frame cap is a test bound, never a game timer.
