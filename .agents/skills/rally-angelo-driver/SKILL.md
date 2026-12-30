---
name: rally-angelo-driver
description: Refine Doodle Rally cat geometry or facial and motion pivots against the supplied 16 angles in Angelo.
---

Read docs/STUDIO.md and the target folder in game/assets/characters/turntable. Compare the selection art, rear cutout and in-engine side view. Model with +Y forward in Angelo. Keep the head, blinks, ear bowls and tail local to their pivots. In tools/art/angelo.py preserve the swatch and parent contract used by bake(). Start from a copy of the chosen .blend for manual sculpting. Use the default blend build for those edits. Generate only when intentionally replacing derived source files.

Review a matched turntable plus real rear-camera captures. Confirm eyelids close at their own pivots, contact between chin and mouth, paws on rim, and a clear outline around the seat during steering. Keep each tail sculpt in the editable scene only. Use `GUIDES` in tools/art/portrait.py for head proportions, eye spacing and UV landmarks. Preserve both UV sets and the vertex colours for studio_portrait.gdshader. Keep the front and rear menu files unchanged. Run `--showcase` with a fresh label to compare with the illustrated front view. Add `--blink` for a closed-lid check. Capture both `--views` and `--chase` with the matching `--racer` index. Verify Reduced Motion in game/tests/studio_assets.gd. Preserve slot order, illustrated cards and Mak-Doong’s halo.
