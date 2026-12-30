---
name: rally-art-qa
description: Import, optimize and visually compare Doodle Rally meshes, including Metal rendering and split-screen performance.
---

Use python3 tools/art/build.py --source check with GODOT set. Examine primitives, textures, moving parents and bounds before changing geometry. Compare the same --course and --quality in game/tests/studio_drive.gd through tools/art/review.py. For a new matrix use separate labels until reviewed. Run tools/art/inspect_frames.py, then review docs/studio.html for matched captures. Read the raw logs for missing frame draws, script errors and negative texture totals. Never turn a negative device counter into an absolute value. Verify texture payloads with studio_assets.gd on Metal.

For excess draws join within rigid links and use per-vertex colours. For distant small parts check generated LODs, shadow modes and visibility hysteresis. Preserve the race camera, adaptive scales and timing sample count. Run tools/test.py and applicable tools/test_render.py cases. Compare the 16-view sweep and 1P, 2P and 4P before selecting defaults.
