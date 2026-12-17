# Illustrated enemies in M0

The creator approved the illustrated roster and corrected boss indicators in revision `adebb62eb46fbfe668c48c97d0ceb51617093bd6`. The runtime uses the original 16 atlases, their 276 authored frames and their original anchors. The manifest retains its historical review metadata so its bytes stay reproducible. Source boards and provenance for Package 003 remain in the private Art repository.

## Ordinary play

Start at the Garage, select a hero and a map, and start a run. The existing combat IDs and clocks select the illustrated poses. The terminal objective keeps its original presentation. Boss warnings, portraits and edge indicators use the encounter's own art, including the Berserk phase of Big Hater. The gallery, historical Lab and F8 comparison are unavailable in this mode.

## Verification

`scripts/validate.sh` checks atlas hashes, frame bounds, bindings, boss presentation and review isolation. `scripts/build_web.sh` verifies the exported pack from outside the source tree. It starts the Garage and loads all frames with the ordinary preset. A successful export records the revision and pack checksum in `build.json` and the pack inventory in `asset-manifest.json`.

## Explicit QA only

In the editor, start the project with `-- --illustrated-enemies --enemy-v2-review` for the gallery and the historical Lab. F8 toggles the comparison in review mode. The protected Web preview uses `ENEMY_ROSTER_REVIEW=1` and also retains the standalone comparison at `/?lab=passive-vfx`. Synthetic encounters exercise presentation independently of ordinary progression.
