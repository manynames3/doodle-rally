---
name: rally-kart
description: Build a Doodle Rally kart family using Sculta chassis parameters, Angelo bodywork and Godot paint controls.
---

Start from FAMILIES and kart() in tools/art/sculta_parts.py. Use a distinct source name for a variant. Shape panels and arch sweeps in tools/art/angelo.py. Keep all four axle pivots at ±1.12, 0.591, ±1.08 in Godot, with -Z forward. Join surfaces only within the moving link. Paint names must survive the bake for earned colours. The existing exhaust function owns outlets and flames.

Stage a new family with python3 tools/art/build.py --source generate --stage NAME. This still creates authoring files. Inspect the front panel in profile and rear suspension at racing distance. Check the collision replays before enabling a family. Do not retune physics to fit bodywork.
