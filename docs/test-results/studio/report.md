# Desktop Dojo on Apple M5 Max

Godot 4.7.2 • Forward+ • Metal • 1280 × 800 • eight racers • course 0

Each pair reads **original → updated**. Values cover the whole window, including all active cameras. The timed drive begins at 40 m, advances 420 fixed 60 Hz steps and measures the last 360 intervals between rendered frames. Mesh counts are frame averages including shadows. The render scale stays at the preset value during QA. Each cell is one short local run. OS presentation and cache state affect these numbers. Small timing differences are inconclusive.

## Race performance

| Preset | Players | Median ms | p95 ms | Triangles | Change | Draw calls |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Smooth Motion | 1 | 16.70 → 16.65 | 23.69 → 17.13 | 954,712 → 392,250 | -58.9% | 1,034 → 896 |
| Smooth Motion | 2 | 16.73 → 16.66 | 24.18 → 17.54 | 1,718,692 → 609,014 | -64.6% | 1,977 → 1,746 |
| Smooth Motion | 4 | 16.69 → 16.67 | 25.14 → 17.16 | 2,731,873 → 889,676 | -67.4% | 3,047 → 2,623 |
| Balanced | 1 | 16.67 → 16.66 | 24.93 → 17.07 | 954,690 → 392,259 | -58.9% | 1,033 → 896 |
| Balanced | 2 | 16.65 → 16.65 | 25.71 → 17.66 | 1,718,802 → 609,066 | -64.6% | 1,977 → 1,746 |
| Balanced | 4 | 16.72 → 16.67 | 23.87 → 17.64 | 2,731,798 → 889,732 | -67.4% | 3,046 → 2,624 |
| Full Detail | 1 | 16.64 → 16.66 | 25.86 → 17.42 | 1,290,941 → 533,826 | -58.6% | 1,230 → 1,158 |
| Full Detail | 2 | 16.73 → 16.66 | 24.80 → 17.03 | 1,718,792 → 609,227 | -64.6% | 1,977 → 1,746 |
| Full Detail | 4 | 16.64 → 16.65 | 24.18 → 17.17 | 2,731,801 → 889,832 | -67.4% | 3,047 → 2,624 |

## What each change costs

Single-player Balanced uses the same drive and camera for each variant. The original was captured before runtime changes. The two isolated passes use the corresponding legacy switch.

| Variant | Median ms | p95 ms | Triangles | Draws | Materials | Load ms | Warm pipelines |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Original](before/metrics.json) | 16.67 | 24.927 | 954,690 | 1033 | 188 | 1598 | 54 |
| [Eight cats and karts](kart-only/metrics.json) | 16.66 | 17.229 | 389,131 | 921 | 142 | 445 | 71 |
| [Desktop scenery](world-only/metrics.json) | 16.611 | 22.495 | 957,669 | 1008 | 175 | 1988 | 67 |
| [Combined](after/metrics.json) | 16.664 | 17.07 | 392,259 | 896 | 129 | 451 | 74 |

## Loading and scene complexity

Load spans the ordinary race launch, including scene construction and scheduled frame waits. Material counts cover unique active geometry materials under the race root. Instances count placements inside MultiMeshes. Pipeline counts are deltas across mesh, surface, canvas, draw and specialization counters. They count compilation events. The test does not measure compiler duration. Warm-up includes the launch and first 60 frames.

| Preset | P | Load ms | Nodes | Materials | Instances | Objects/frame | Warm pipelines | Race pipelines |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Smooth Motion | 1 | 1598 → 672 | 2,417 → 2,252 | 188 → 129 | 2,237 → 2,110 | 1,837 → 1,734 | 44 → 60 | 1 → 1 |
| Smooth Motion | 2 | 1561 → 593 | 2,409 → 2,244 | 188 → 129 | 2,237 → 2,110 | 3,297 → 3,118 | 44 → 60 | 1 → 1 |
| Smooth Motion | 4 | 1584 → 486 | 2,409 → 2,244 | 188 → 129 | 2,237 → 2,110 | 5,689 → 5,364 | 44 → 60 | 0 → 0 |
| Balanced | 1 | 1598 → 451 | 2,417 → 2,252 | 188 → 129 | 2,237 → 2,110 | 1,836 → 1,734 | 54 → 74 | 1 → 1 |
| Balanced | 2 | 1581 → 997 | 2,409 → 2,244 | 188 → 129 | 2,237 → 2,110 | 3,297 → 3,119 | 44 → 60 | 1 → 1 |
| Balanced | 4 | 1588 → 684 | 2,409 → 2,244 | 188 → 129 | 2,237 → 2,110 | 5,688 → 5,364 | 44 → 60 | 0 → 0 |
| Full Detail | 1 | 1628 → 480 | 2,417 → 2,252 | 188 → 129 | 2,237 → 2,110 | 2,033 → 1,996 | 54 → 74 | 1 → 1 |
| Full Detail | 2 | 1574 → 473 | 2,409 → 2,244 | 188 → 129 | 2,237 → 2,110 | 3,297 → 3,118 | 44 → 60 | 1 → 1 |
| Full Detail | 4 | 1598 → 478 | 2,409 → 2,244 | 188 → 129 | 2,237 → 2,110 | 5,689 → 5,364 | 44 → 60 | 0 → 0 |

## Texture memory

The Metal device-wide texture counter returned negative values. Raw values remain in the JSON logs and cannot be used as a VRAM total. A separate Metal run reads back unique 2D textures bound directly to world and kart geometry materials, including available mip levels. This excludes render targets, sky, UI and driver allocation overhead. The updated heads bind the existing menu art for views 00 and 08 of each driver. The engine shares these resources wherever the same image is loaded.

- [Before](materials-before.log) · 8 textures · 26,552,579 bytes
- [After](materials-after.log) · 24 textures · 116,031,043 bytes

## Verification

[Import and rig checks](import.log) · [Regression and collision log](regression.log) · [Roster render cases](roster-renders.log) · [Frame checks](frames.log) · [Packaged Mac](packaged.log) · [Interactive comparison](../../studio.html)
