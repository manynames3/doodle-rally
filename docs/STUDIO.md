# The Cat Racers roster and Desktop Dojo

[Open the local comparison viewer](studio.html) · [Watch the paired drive](../screenshots/studio/drive.mp4) · [Review the measurements](test-results/studio/report.md) · [Browse editable assets](../art/source/)

The comparison viewer records the earlier studio study against 1.6.3 at `d34af2c`. For the 1.7.0 models see the [Rally Club lineup](../art/preview/zizi-style/lineup.png). The six revised driver scenes and their generator are now the defaults. The original race geometry remains available. All existing character cards, portraits, turntable images, stats, handling, contact dimensions, navigation and track samples are unchanged.

## Art direction

A kitten should be identifiable in silhouette before any small markings resolve. Use a low seated posture, soft cheek volume and tapered ear rims. Keep the outline around the seat clear. Treat enamel as a broad reflecting surface. Restrict bright metal and hot accents to the wheel rims and mechanical parts. Use the paw emblem as a recurring shape on the hood, brake light and track furniture. At speed, a landmark needs a clear outline, one story and a legible route under it.

### A · From Zizi to eight playable drivers

The original 3D face scaled features around a high pivot. In profile the open mouth sat ahead of the muzzle, the pupils read small, and the thin tail disappeared behind the seat. The illustrated pack varies camera and pose, with two near-front frames and a tail sometimes hidden in the rear view. [The original cutout](../game/assets/characters/core/zizi/selection/select_sprite.png) supplies the white tip and [the rear art](../game/assets/characters/reference/hires/zizi_back_hires.png) supplies the engine, spoiler and paired shock layout.

The [Zizi model](../art/source/zizi.blend) has a rounded muzzle, a white chin and bib, dark nose, gold eyes, curved paws and a continuous cheek and brow. Earlier builds gave different cats similar round eyes and smooth coats. The current [roster](../screenshots/studio/drivers.png) uses the markings and expressions of the supplied character art directly. Zizi’s open smile, Luna’s winged eye markings and Milo’s lashes are part of the moving mesh materials.

Each [guide](../tools/art/portrait.py) records the eye line, nose, mouth, ears, jaw, cheek width and crown on a 512-unit grid. The model has two UV sets, one on the muzzle and one wrapped around the back of the skull. The [portrait shader](../game/scripts/studio_portrait.gdshader) uses the existing front and rear turntable textures (00 and 08). Vertex red controls the transition around the temples. Green and blue locate the eyelids. Ear bowls and curved eye surfaces have their own geometry. Under the eyes the shader samples nearby fur and draws a closed lid during blinks. The maps follow the head continuously around the turntable. The body and paws keep the opaque short fur material. The editable Angelo file shows modelling swatches. Use Godot to review the mapped materials and dynamic paint.

The karts retain the original axle centres and handling. Curled paws fit around the lowered wheel, with a dark reveal and an underside gradient on the painted panels. The editable scene retains each tail sculpt. The race export keeps only its pivot so the tail stays out of view during steering, boosts and finish poses. The real-time kart is narrower in front view and its body fur is simpler than in the illustrations. Texture detail softens around the temples in profile. Sharing the existing turntable textures avoids new image files, though the race now keeps two full maps per cat resident. The [material audit](test-results/studio/report.md#texture-memory) measures the increase.

The rigid hierarchy retains independent blink, ear, head, driver, steering and wheel pivots. Godot supplies steering lean, blink, ear flick, idle breathing, a boost tuck, a landing squash and a short hop or bowed posture at the finish. Reduced Motion holds the expressive links still. The kart still steers and rolls. Results overlays can obscure gestures. The rig is procedural and has no skeletal animation clips.

### B · Desktop Dojo

The old rectangular pencils rose out of the top of the chase view. Bunting crossed the words on the first ruler. The [gate](../art/source/gate.sculta) now uses sharpened hexagonal pencils, ferrules, alternating marks, tape and side pennants. Both original Label3D names and distances remain intact. The [pit](../art/source/pit.sculta) uses a shorter, flared holder with splayed pencils, a paw medallion, folded covers, stacked pages and a binder clip. The nearby mug label now fits its cup. Cardboard supports sit below the paper to prevent triangular patches of exposed backing. All four desk layouts use the new art in cat mode.

Each prop bakes to one vertex-painted mesh, instanced through the existing 120 m tile batches. The original camera, adaptive scaling, shadow policy and 60 Hz simulation remain in place. The first neon portal gets paired [paw beacons](../screenshots/studio/themes/beacon.png) on the existing pause-aware animation clock. The [wharf](../screenshots/studio/themes/wharf.png) adds a hut, boat and deck around the existing lighthouse site. The [alpine study](../art/preview/alpine.png) is opt-in because its stylized trees clash with the textured forest and the existing trees can obscure its entrance. Block Racers stays on the original geometry.

## Local tools

- The existing [Angelo](https://angelo.studio/docs) app reported Blender 5.3.1. Its [external integration](https://angelo.studio/docs/external-apps) was configured for Codex and Claude Code. We used the native app in a separate background process, with no delegated AI requests.
- [Sculta](https://github.com/wrong-nebula/sculta) 0.4.7 and its MCP server were installed. Codex already had both integrations. Claude Code gained a project-local stdio entry for `sculta-mcp`, following the [agent setup guide](https://github.com/wrong-nebula/sculta/blob/main/docs/agent-setup.md). The configured local server commands completed initialization and tool discovery, with 80 Angelo tools and four Sculta tools. Claude Code may ask to trust a new checkout. Its trust preferences were left intact.
- `sculta`, Python 3 and the Angelo executable are authoring tools only. Players need none of them. The review video uses FFmpeg. Set `GODOT` to the 4.7.2 executable. `ANGELO` defaults to the standard macOS location. No paid APIs or asset upload are involved.

## Build and review

Run from the repository root. First check the current GLBs and Godot imports. The staged operation then bakes a scratch copy of the edited sources for inspection.

```sh
export GODOT="$HOME/.cache/codex-godot/4.7.2/Godot.app/Contents/MacOS/Godot"
python3 tools/art/build.py --source check
python3 tools/art/build.py --stage zizi gate pit
python3 tools/art/build.py zizi gate pit
```

The default reads the editable .blend files and writes game GLBs only after the geometry audit. `--stage` keeps GLBs under test-output/staged. Keep one material swatch and one pivot parent per source mesh. Apply sculpt modifiers before baking. The optimizer joins by pivot and finish, moves secondary colours into vertex attributes and leaves dynamic paint and fur to Godot. Keep the runtime GLBs, .import sidecars and script UIDs together. Godot generates shadow meshes and LODs at import.

| Input | Command | Files regenerated |
| --- | --- | --- |
| Edited Angelo scene | `python3 tools/art/build.py zizi` | GLB and import cache |
| Edited Sculta-Pipe | `python3 tools/art/build.py --source sculta pit` | Sculta preview, Angelo scene, GLB and cache |
| Generator parameters | `python3 tools/art/build.py --source generate gate` | Sculta source and everything downstream |

The last two commands replace the corresponding editable .blend even with `--stage`. Preserve hand edits before reconstructing. Use a new name for a family study. The included [touring](../art/preview/touring.png) and [sport](../art/preview/sport.png) variants vary width, wing span, rise, accents and colour. They use Zizi as a fit check and are outside the game. Changes to the silhouette belong in `tools/art/angelo.py`. Structured assemblies and dimensions live in `tools/art/sculta_parts.py`. Sculta and Angelo are Z-up. The driver faces +Y and signs face −Y. GLB converts the driver to Godot −Z. Axle centers stay at (±1.12, 0.591, ±1.08) metres.

### Repeatable comparisons

Each label writes captures under screenshots/studio and logs under docs/test-results/studio. Use a fresh label for new iterations. The commands below reproduce the viewer's dataset when intentionally refreshing the comparison.

```sh
python3 tools/art/review.py before --legacy both --views
python3 tools/art/review.py after --views
python3 tools/art/review.py before --legacy both
python3 tools/art/review.py after
python3 tools/art/review.py kart-only --legacy world --quick
python3 tools/art/review.py world-only --legacy kart --quick
python3 tools/art/inspect_frames.py
python3 tools/art/report.py
python3 tools/test.py --godot "$GODOT"
python3 tools/test_render.py --godot "$GODOT" --out test-output/metal --jobs 1 desktop_race drive_desktop_dojo split_screen_race four_player_race
```

For a single comparison, use both `--views` and `--chase` with a slot from 0 to 7. The original and updated chase images use the same track art and start settings. The HUD clock can vary slightly. Angle 00 is front and 08 is back. Inspect mouth contact at 04 and 12, paws and steering at 02 and 14, a clear outline around the seat and spoiler at 06–10 and rear lighting on the actual course. The camera follows an approximate set of headings because the illustrated viewpoints are uneven. Look at the approach and the bend before accepting a sign. For a live comparison pass `--legacy-art=kart`, `--legacy-art=world` or `--legacy-art=both` after Godot's `--` separator. Pass `--studio-alpine` to preview the quarry study.

The [read-only image checks](test-results/studio/frames.log) use FFmpeg to spot blank, duplicate, clipped or unchanged renders.

The 97, 168, 220 and 780 m frames reset the grid after timing. Drive and split images show the moving run's end. The initial baseline used a fixed HUD time for these images. The video captures both clocks live. The standalone timing runs exclude frame readback. Regenerate the silent, paired 30 fps clip separately.

```sh
python3 tools/art/review.py before --legacy both --film
python3 tools/art/review.py after --film
ffmpeg -framerate 30 -i test-output/film/before/%03d.png -framerate 30 -i test-output/film/after/%03d.png -filter_complex "[0:v][1:v]hstack=inputs=2,scale=1920:600:flags=lanczos,format=yuv420p" -an -vcodec libx264 -crf 17 -movflags +faststart screenshots/studio/drive.mp4
```

### Roster

Each slot has its own editable Angelo scene and Sculta kart source in `art/source`. The game resolves driver names from `rally_data.gd`. The gallery uses the menu ordering. The underlying simulation keeps the slot order below.

| Slot | Face and coat | Kart and rear cues |
| --- | --- | --- |
| [0 Zizi](../art/source/zizi.blend) | Tuxedo coat, gold eyes, white chin and toes | Striped red hood, charcoal crown and rolled spoiler |
| [1 Luna](../art/source/luna.blend) | Silver tabby, green eyes and small smile | Split bars, blue collar and low blue engine cover |
| [2 Milo](../art/source/milo.blend) | Pale coat, sculpted pink bow, lashes and pink cheek marks | Pink collar and rounded pink rear deck |
| [3 Biscuit](../art/source/biscuit.blend) | Orange tabby, white muzzle and amber eyes | Broken ginger stripes and orange wing tips |
| [4 Mochi](../art/source/mochi.blend) | Siamese mask, blue eyes and dark paws | Dark ears and violet wing with end plates |
| [5 Pumpkin](../art/source/pumpkin.blend) | Orange blaze and green eyes | Broad bars, green deck and orange trim |
| [6 Mak-Doong](../art/source/mak-doong.blend) | Asymmetric calico, pale muzzle and a tilted gold halo | Ginger crown, cheek tufts and paired upper outlets |
| [7 Nori](../art/source/nori.blend) | Grey tabby, white blaze and green eyes | Sweeping bands, dark collar and yellow spoiler |

Regenerate the gallery with the following commands. Choose fresh labels during development. Both versions of Mak-Doong use the same wider studio lens to keep the original halo in frame. This setting affects only the turntable.

```sh
slot=0
for name in zizi luna milo biscuit mochi pumpkin mak-doong nori; do
  python3 tools/art/review.py "original/$name" --legacy kart --views --chase --racer "$slot"
  python3 tools/art/review.py "roster/$name" --views --chase --racer "$slot"
  python3 tools/art/review.py "display/$name" --showcase --racer "$slot"
  slot=$((slot + 1))
done
python3 tools/art/inspect_frames.py
```

To assemble the roster in menu order from the low-angle Godot captures, run the following from the repository root.

```sh
for name in luna milo biscuit zizi mak-doong mochi pumpkin nori; do
  printf "file 'file:%s/screenshots/studio/display/%s/view_00.png'\n" "$PWD" "$name"
done | ffmpeg -v error -y -f concat -safe 0 -protocol_whitelist file,pipe -i pipe:0 -vf 'scale=394:394:flags=lanczos,tile=4x2:padding=3:color=0xFCF6E7' -frames:v 1 screenshots/studio/drivers.png
```

The default gallery pairs menu art with the race model in a low front-facing studio rig. Choose **Include 1.6.3** to use the matched camera and lights for both 3D models. The illustrated angles are approximate. Add `--blink` to a fresh label to check closed lids in the front view. Always check the silhouettes in chase view and the face from both sides. All race exports omit the tail mesh. Keep the empty pivot and the editable sculpt for future posing.
