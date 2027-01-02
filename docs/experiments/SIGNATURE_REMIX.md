# Signature & Remix | CPK-RMX-M0-001
Experimental only. Based on Game 201d18b3dd44df94a8b63d5d3ab2c05cc7011312, Canon 1567ada77135bc90ffc96a13e7ce3a65f043e2ce issue 63. No canonical adoption or production deployment. Restore the original main scene and discard this branch for rollback.

Trial contract before implementation
- Three entry choices. Every mode uses session memory only. Classic uses original rules. Controlled Lab builds never count as natural evidence.
- Fixed starter, two shared slots and four passive slots. No replacements or rarity rolls. R2 +25%, R3 mechanic, R4 +50% total and 0.9 interval. Passive cap two except single-rank No U. Preserve XP, Aura, Flex, 600s boss arrival and 30,000 HP.
- Three legal cards at levels 2–13,15,17,20,23. Starter or upgrade, shared acquisition and exploration where possible. Independent seeded draft stream. Two bankable evolution choices at 240/420 seconds. One per R3+ weapon, either branch, no passive prerequisite. At inventory saturation offer a recovery only to fill an otherwise missing card.
- Trial 115 keyboard reach, earned close sustain, actual source absorption only, 50% Cope conversion up to 0.5P. Reuse existing damage, collision, proc and shield resolution. Authored density pulses, two/three ranged warnings, visible recovery and punish. No performance-based adaptation.

## Playing this private experiment

Choose Classic Run or Remix Run, select an appearance in the Garage and press Play. Pick an arena and start. Use the normal movement, aiming, pause and Flex controls. Pick a card then confirm. For an evolution, select the weapon first and confirm one of its two branches. Return to the Garage to change modes. Retry starts a new run. The original save file is neither loaded nor saved. This experiment changes only the branch entry point, with no edits to Classic scripts, authored scenes, combat assets or save formats.

Combat Lab is deliberately different. Select opening wave or Big Hater, the signature rank or branch, up to two different shared weapons and up to four different passives. Pick the identity and arena as usual. All Lab weapons start at R3 and passives at R1. Duplicate choices collapse. The boss fixture sets the clock to 600 and skips earlier events. No drafts, no session persistence. The Lab is never natural evidence. Branch A/B correspond to the left/right columns in issue 63. The bounded recorder comes from c3a54c324b130878d3c2b564bfae6255d2405cf5 tests/passive_vfx_lab/qa_recorder.gd. Its in-memory samples are diagnostic only, with no automatic upload.

## M0 values for playtesting

P is original hero power times 1 + 0.01 per level after the first. Mastery applies to existing weapon coefficients. Classic rarity tags remain as renderer compatibility data only. Equipment never expires. The draft uses a separate Mulberry32 stream seeded from the hero. At saturation offer 8% recovery and only if still short an 8% 10s shield. Both consume a pick. No reroll. Banked tickets reopen as soon as an eligible weapon exists, even after the second window.

| Weapon | Rank 3 | A | B |
|---|---|---|---|
| No Cap | +6 radius, +2 pierce | 75% line at 0.55s | 90% return aims at player at 0.65s |
| Ratio | +60% secondary | two extra 60% shots | 80% lead and up to three 70% splits |
| Brainrot | +25 radius | two 55% nearby impacts | 65% radius, 180% power |
| Keyboard | 135° sweep | every third pair adds wide finisher | +1P every third connected pair on same target |
| Hammer | +30 reach | 70% fissure | +15 stagger, 145% power, 125% interval |
| Grass | 25% slow for 2s | alternate full circles | 1.2s trail of one-second patches |
| Cope | 6% shield on contact | +5% separate shield | half spent Cope up to 0.5P per bash |
| Hands | +35 slam radius | double slam | 68% interval, 70% slam |
| Space | +30 radius | 4% protection on connection | 65 displacement on non-bosses, 145% power, 125% interval |

Each connected primary activation pays counters once. Secondary contacts never fire another primary or charge Aura. Existing shield, mitigation, stagger and primary Aura caps apply. Passive pool and dependencies:

- Streak requires a projectile. Every fifth volley adds one pierce and 20% primary damage per rank. Wi-Fi fires at most every 0.8s for 0.4P per rank inside its fixed radius 160 zone.
- Cook and Homie require a close weapon and contact within 175 units. Five stacks within rolling three-second windows empower the next close hit by 1P per rank. Homie heals 3/4% with a four-second cooldown.
- Big Chad converts half its own absorbed shield to the next connected attack up to 0.5P. Viral gives three connected activations +25% per rank after Flex.
- Caught gives +5% speed per rank and loads a 25% slow after moving 300. Meme needs an area weapon and gives +12% radius for −5% power per rank. Built adds 8% HP and 8% untagged recovery per rank. Six, So Back and reactive No U use original resolvers. No U is a single-rank draft option.
- Minutes repeat a 32s build, 16s peak at 82% spawn interval, 12s relief at 145%. Every fourth ordinary peak ID from wave two favors Reply Goblin, then Ping Sniper from wave four. Relief replaces shooters and rams with Phone Guy. Two ranged warnings through wave three, then three. One second movement recovery after firing.
- Big Hater retains normal HP, damage, attack order, phase transitions, berserk and hazards. Cone locks 0.55s before impact. After the last active zone the boss stops moving for 1.5s with 10% extra incoming damage. Stagger takes precedence at 15%. Status text identifies dodge, danger, punish and stagger.

## Focused commands

Use separate temporary HOME and XDG data/config roots with Godot 4.7.2 and imported existing assets. From project root:

    godot --headless --path . --script res://tests/remix/contracts.gd
    godot --headless --path . --script res://tests/remix/slice.gd
    godot --headless --path . --fixed-fps 15 --script res://tests/remix/play.gd

Append -- 1 or -- 2 for the other two kits. Only play.gd is an input-only run. Its square path, first-card policy and immediate Flex are intentionally simple, with no claim about competent player survival. An exit zero after loss means the result and Retry worked. Record TTK only on a natural boss kill. Controlled tests directly set fixtures and are not playthroughs. Browser, human feel, boss reach, build viability and completion time need independent playtests.
