# Combat V2 session record

CPK-M05-COMBAT-DESIGN-V2-001 · Experimental only · [Creator guide](REVIEW.md) · [Matrix 0.2](../../scripts/review/combat_v2/matrix.json)

## 01 • Scope and references

- Game main `f40e6b861b1646cdae7fc51a8b435513b8787521` (#175). Reused the map controls, Lab and scoped Solo hooks from open #176 `a0569a9147268fec694eab12a8e58eda0b1569be`. No merge or candidate artwork import. Standard exports exclude the new folder on every preset.
- Canon main `7c0165694ffe5d5355c16109e30323f1e43a84b7`. Bounded CPK-GDD-V4-0-2026-11-13-01 inherits V3 Solo, with D-04 and later decisions including Six → Seven V3 and reactive No U V4. The older periodic No U language is superseded. No change to either resolver or asset pack. Art Pipeline main `4326cc6b892572c5e4c9206f87f6102ea9aed15c` (#36 review), QA Evidence main `9310e63659f6e3970083cc804b63fd62560a14b2` (Six → Seven evidence). Session evidence stays with this experiment.
- V0.1 workbook SHA-256 `7ed79f57cc9fb94a02d35d7e241d1e48e3b5dc0306c94ab662ef40e78720e6f1`. Build rows supply all twelve presets. The JSON is the only preset source. Weapon and passive catalogue entries describe the study. Runtime numbers live in the resolver. In particular, Solo checks Unbothered on each third cast that connects, gives self protection and applies tank support scaling. The study describes third successful strike and ally coverage. Streak counts ranged casts including blast, Cook counts a shared primary once, and Wi-Fi and Viral take the stronger temporary rate. No baseline reinterpretation.

## 02 • Change register and design review

- No Cap rewards aim with a flat 25% premium on targets after the first in the same primary shot. No compounding, extra shots, new proc event or secondary bonus. Ratio retains its fast confirmation niche. Brainrot keeps delayed area denial and bounded splash.
- Keyboard Warrior gets a 180° pair after two connected activations within rolling 1.15 s windows. The pair spends readiness on emission and a hit can start the next chain. Ban Hammer keeps disruption and boss stagger. Touch Grass keeps pursuit control. A broad movement bonus would duplicate Cool Kid’s existing trait.
- Effective Cope absorption primes one return for 2.25 s, with 20% more radius and 25% more impact. Repeated absorption only refreshes. Shield amount and cap stay fixed. Chad Hands keeps third-success offense and Personal Space keeps territorial weakening. Tank survival is the main tuning risk.
- Four feedback changes cover eight REFINE entries. Streak shows the next empowered attack, Wi-Fi/Viral show eligibility and the strongest bonus, Cinema/Squad separate direct weapon and support windows, and Back/Sigma/Big Chad display remaining shield by source. Existing heal feedback remains. Fifteen KEEP entries include Common stats, Cook, Homie, It's So Over, Six → Seven and No U. Five FUTURE_ONLY entries remain unavailable.
- The one legendary decision still trades a weapon transformation against Cinema burst, Squad support, Sigma recovery or reactive No U. For progression, prioritize the named primary, fill matching common stats, then chase the conditional passives and listed legendary. Presets skip offer RNG. No economy or rarity changes. Glass Cannon, Berserker, Heavy Hitter and Spray would require additional cost tuning or projectile attribution. Deferred to isolate positioning and shield conversion.

## 03 • Execution

Linux x86_64, Compatibility, Godot 4.7.2 stable official ed1daf0bf. Engine and Web templates matched the repository SHA-256 pins. Runtime `8de04d1f3c786fd596b26cff12e0d478d7e0b914`, final test and Web revision `c883f7fb02426d00cf507d95cdc6582b0c1b8bb6` with identical runtime. Commands below use the verified binary.

```bash
export GODOT=/tmp/g
"$GODOT" --headless --import
for t in combat_v2 hero_combat legendary_combat passive_effects signature_flex boss_lifecycle solo_offer_rules profile_store enemy_patterns run_clock; do
  "$GODOT" --headless --script tests/test_$t.gd
done
BUILD_SHA=$(git rev-parse HEAD) "$GODOT" --headless --script tests/test_combat_v2.gd -- --combat-v2
for flag in '' --combat-v2; do
  "$GODOT" --headless --script tests/review_unprotected_run.gd -- --strategic $flag
  for n in 452 453; do
    "$GODOT" --headless --script tests/review_unprotected_run.gd -- 2 "$n" --strategic $flag
  done
done
mkdir -p build/standard
"$GODOT" --headless --export-release Web build/standard/index.html
python3 tests/six_to_seven/review_export.py --verify build/standard/index.pck
bash tests/combat_v2_web.sh
```

- FAIL then PASS. A literal percent in the fifth-shot caption raised script errors despite a zero exit status. Escaped it, added a trigger assertion and checked logs. Corrected the Web verifier’s Python import path and repeated the export.
- PASS. Ten standard tests above, two Web exports and pack inspection. Standard pack has zero combat_v2 entries. Review includes both compiled scripts and matrix. Review PCK SHA-256 `c99d96676db6239e15f9c734fd8ddb9758e6ef7efc15e6a85318e4215018a207`.
- PASS. [48 paired comparisons](lab.jsonl), 12 s each at 60 Hz with stationary targets, seeds 451 and 452 in both densities. Flex at start except T4. QA Scenario validation and QA Recorder events run in the test harness. JSONL captures the result payloads. No new recorder in release. Seed changes need not change static target geometry.
- Cast counts and successful primary counts matched in all pairs. Per-cast yield is weapon HP damage divided by casts. Damage excludes overkill and enemy shield. Flex is the existing separate metric. Waste counts unused shield on refresh and expiry, excluding cap overflow. Procs track the new cues only. Mean headless step cost was 0.173 ms baseline and 0.168 ms V2 under shared load. No inference about rendered frame rate.
- At seed 451 R2 gained 10.1% total damage in the lane and 3.6% dense. M2 gained 2.6% and 0.9%. M1 triggered sweeps without gaining damage. T4 gained 3.1% and 1.9% with identical absorption and healing. Early Rampage intercepted the fixture hits in T1–T3. The test isolates layer order separately.
- NOT RUN. Human feel, mobile performance, rendered frame profiling, exhaustive legendary permutations, isolated boss DPS, complete CC uptime, every passive proc rate and statistical offer frequencies. No hosted deployment. No canonical amendments.
- Rollback by switching to Baseline before Start Run, using an ordinary export or closing this branch and returning to the pinned main. No save migration. Keep the local review on its own origin.

## 04 • Final checks

- PASS for execution of [ten unprotected strategic runs](runs.csv). All ended in defeat. Seed 451 gave Sigma 154.7 → 153.8 s and Cool Kid 542.45 → 542.45 s. Alpha reached the boss on two of three V2 seeds versus zero baseline. Survival rose from 402 → 869 s, 545 → 888 s and 279 → 291 s. Equipment, decisions and recovery diverge after kills. Retain the experimental gate pending manual Tank review. One melee route showed no measurable benefit.
- PASS for local Chromium WebGL2 smoke at 1280×720. Served the review directory over loopback, selected Ruin Alley, cycled Passive twice, launched R2, swapped with C, returned via F, switched to V2 and entered Start Run with one starter and empty passive slots. No script errors. Software WebGL reported readback stalls during screenshots.

## 05 • CPK-M05-COMBAT-V2-PREVIEW-001

Subsequent creator authorization covered one protected Preview only. Earlier local-only guidance remains applicable to any further deployment.

- READY 2026-12-20 21:22:57 UTC, [direct protected Preview](https://aura-farmer-godot-6fwhb3aog-pedroestrela6-8110.vercel.app), deployment `dpl_CsgnzrCNo7bepeJArpT61HAiDKBg`, team `pedroestrela6-8110`, project `aura-farmer-godot` (`prj_3LaQVHHdexAvm7ZFwAgOYdpu20jM`). Vercel Authentication enabled for previews before and after.
- PR #177 head confirmed twice at `a609146ee88967930cc7be0731f14a859f169972`. Only four documentation files changed since the validated c883f7f export. Reused the original export with only build.json and asset-manifest.json regenerated in staging. Reassembled split static binaries with a preview-only shell command. No ordinary Web build or gameplay changes.
- PASS. All 47 uploaded input digests matched Vercel's file listing. Remote build logs confirmed all 19 SHA-256 checks. Authenticated Vercel fetch returned HTTP 200 for /, /build.json and /asset-manifest.json. Both JSON responses exactly matched staging, covering 17 files and 560 packaged assets. The HTML appended only Vercel feedback tooling.
- PASS by artifact identity. The 93,007,520-byte PCK has the SHA-256 recorded in §03. Inspection found combat_v2_review in project.binary, compiled rules and Lab, the exact matrix with R1–R4, M1–M4 and T1–T4, three kits and six verified identities. The connector did not return a usable binary for independent post-download hashing.
- BLOCKED direct hosted Chromium navigation. The Cloud network policy excludes this Preview host (ERR_TUNNEL_CONNECTION_FAILED). PASS local Chromium fallback using fetched HTML and verified static files with external toolbar blocked. R2 loaded in V2, C reloaded Baseline, F returned to setup and ordinary Start Run reached the entrance countdown. Zero script errors.
- Production alias aura-farmer-godot.vercel.app and latest READY production deployment both remained `dpl_GugttiM2uEA9FL6US8TjDThiurnF` at f40e6b861b1646cdae7fc51a8b435513b8787521. Both PRs remained open. No promotion, merge, protection change or paid add-on.

## 06 • CPK-M05-COMBAT-V2-RECOVERY-002

The creator rejected Iteration 1. Its partial reuse of #176 left out the reviewed signature choreography, weapon style, sound and passive art. Starting from a609146, restore those components from a0569a9147268fec694eab12a8e58eda0b1569be for both comparison modes. Keep the integrated Lab only. Pin the source hashes in the presentation manifest, verify them during export and check actual review and ordinary packs separately. The recovered presentation remains experimental. The earlier protected Preview and git revisions remain available.
