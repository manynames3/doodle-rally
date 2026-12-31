# Build status

## Track Adventure 2.0.0 · build 21

The local test run passed eight functional suites, three collision replays, the asset checks and ten touch checks. The new course suite passed 285 checks across all 15 tracks, including air time, ring clearance, landing boosts, both bridge routes, lap changes and shield interactions. An automated driver and seven AI rivals finished three laps on every course on Hard.

The preview was checked on Metal in one-, two- and four-player views. Phone and tablet layouts were rendered on Mac. These checks do not cover play on physical mobile devices or distribution through TestFlight.

## Race Day 1.8.0 · build 20

The local release passed the art check, seven functional suites, three collision replays and ten touch checks. The universal Mac app passed strict signature verification and opened a race in headless mode. An automated driver completed all three rounds of a cup using the exported game data on Metal. The [Desktop Dojo capture](screenshots/1.8.0/desktop-dojo.png) uses a staged race from that export.

The Mac and universal iOS development archives passed signature verification. The phone and tablet previews used the exported iOS game data on Mac with the mobile renderer. Physical-device play and TestFlight distribution remain unverified.

## Rally Club 1.7.0

The shipping roster uses the [Zizi-style models](art/preview/zizi-style/lineup.png). The [Rally Club captures](screenshots/studio/club/overview.png) show an automated time trial and Paw Cup run with an isolated save. The save reloaded five stars, a ghost and the Lagoon paint unlock. Both local player slots were tested as winners in separate split-screen races.

The release source passed the [asset checks](docs/test-results/1.7.0/assets.log), [seven suites and three collision replays](docs/test-results/1.7.0/suites.log). The local universal Mac export passed strict signature verification and [seven headless launch checks](docs/test-results/1.7.0/launch.log). The windowed title check timed out with no connected display. An interactive Mac cup and physical controller testing remain outstanding.

## Local art preview based on 1.6.3

The [eight-driver and Desktop Dojo preview](docs/STUDIO.md) passed seven source suites, three temporal collision replays, imported geometry and pivot checks, and 16 Metal render cases. A separate ad-hoc signed Universal app passed local signature verification and [launched into Desktop Dojo](screenshots/studio/packaged.png). No release was published. Windows, Linux and Intel execution were not tested for this preview.

The [paired benchmark](docs/test-results/studio/report.md) covers all three graphics presets with 1, 2 and 4 players. The updated races drew 58.6% to 67.4% fewer triangles in the nine combined samples. Median frame time stayed around 16.7 ms. Draw counts fell in each run. Launch pipeline counts increased. The material texture audit rose from 25.3 MiB to 110.7 MiB as the race models now sample existing turntable images. This measures bound geometry textures including mipmaps. Total device usage remains unavailable. The [comparison viewer](docs/studio.html) shows the supplied views alongside both 3D models.

## Doodle Rally — Cat Racers 1.6.0

Adds a fourth scenery theme (seaside) and twelve tracks (15 in all) in five cups with podium unlocks, split-screen for up to four players, time trial with ghost replays, key rebinding with PlayStation and Switch labels, earnable kart paints, a menu theme, a final-lap tempo lift and positional rival engines. Fixes the wheel strobe at speed and the thrown fish sweeping through the camera.

All **991 counted functional checks** passed across the seven source suites, with three temporal collision replays and zero violations. The world suite also builds all 15 tracks in both modes and races each one to the finish with seven Hard rivals, races two- and four-player split-screen to the end, and runs a time trial. GitHub Actions runs these on every push and builds the Mac, Windows and Linux apps; the Linux build passes the render smoke test and the Windows build races on a hosted Windows machine under Direct3D 12.

The new tracks cost about the same to draw as the originals of their theme (0.82–0.99 M triangles on desk and neon layouts, 0.88–1.03 M on seaside, 2.5–2.8 M on quarry layouts, in the standard QA frame). Split-screen draws each player's view, so geometry scales with players: 6.5 M triangles for two players on a quarry layout and 3.0 M for four on Glitch Core. Split-screen drops ambient occlusion; three or four players also use a single 70 m shadow cascade, which brought four players on Block Quarry from 10.9 M to 8.3 M triangles and 4,360 to 3,602 draw calls (about 2.1 M per view, under a one-player frame). That is still the case most likely to need a strong GPU.

Measured on the owner's Apple Silicon Mac (Metal, 1920×1080, vsync, ~600 frames each): Block Quarry 1P, 2P and Glitch Core 4P, Seaside 1P all held 60 fps (16.7 ms median and p95); Block Quarry 4P held 60 fps median with a 55 fps p95 (18.3 ms). The same Mac confirmed textured scenery renders correctly and the tire-gap fix removes the wheel ghosting. Not verified: headroom above 60 fps, controllers on real devices, notarization. GitHub's hosted Macs expose a virtual GPU on which textured scenery draws black, so they cannot validate the 3D scenes. See `docs/releases/1.6.0.md`.

## Doodle Rally — Cat Racers 1.5.0

Adds a three-race cup with points and a champion screen, removes the fur strands that rendered as speckle in the chase view, adds a soft fur sheen, renames the blocky mode to Block Racers with original drivers, restores Desktop Dojo's graph paper as a mipmapped texture, shrinks dust, and caps Full detail at a 2560×1440 pixel budget.

Triangles in the standard QA race frame fell from 1.98 M to 0.87 M on Desktop Dojo, 4.97 M to 2.81 M on Block Quarry and 1.95 M to 0.83 M on Glitch Core.

All **955 counted functional checks** passed across the seven source suites, with three temporal collision replays and zero violations. Smooth motion and Balanced now adapt their 3D scale to the machine during a race. GitHub Actions now runs these on every push and builds the Universal Mac app, a Windows build and a Linux build; the Linux build passes the render smoke test and the Windows build launches and races on a hosted Windows machine under Direct3D 12.

All 38 release cases also pass from source under the Forward+ renderer with `tools/test_render.py` on a software Vulkan driver. The 1.5.0 gallery in `screenshots/1.5.0/` was rendered with the Forward+ renderer on a software GPU. Not yet done for 1.5.0: the native release cases in `tools/test_release.py`, native Metal captures, a frame-rate measurement on a physical Mac, and notarization. See `docs/releases/1.5.0.md`.

## Doodle Rally — Cat Racers 1.4.1

Audio now has three course-specific, evolving stereo soundtracks: Desktop Dojo's playful mallet-and-wood palette, Block Quarry's adventurous woodwind-and-brass palette, and Glitch Core's driving synth palette. Each runs for 110–126 seconds, matches the other tracks at 0.130 measured RMS, and uses a generated loop seam below the 0.08 sample-step guard (measured: 0.004, 0.032, and 0.058). Course changes crossfade with equal-power gain; race cues duck music briefly. Twenty distinct generated effects cover race events and items, with a speed-responsive, layered engine loop. Options now separates master, music, and sound-effects volume.

All **940 counted functional checks** passed across the seven source suites, along with six course/mode builds and three temporal collision replays with zero violations. The exported Universal macOS app passed **38 native release cases**, each with a fresh 1280×800 capture. Driving captures ran at 59–60 fps; p95 frame intervals were 16.67–16.95 ms. Screenshots and per-case logs are in `screenshots/1.4.1/` and `docs/test-results/1.4.1/`.

The app is `builds/Doodle Rally 1.4.1.app`; the playable archive is `Doodle_Rally_1.4.1_Mac.zip` beside this repository (281 MB). The app passed strict local signature verification and the ZIP passed integrity verification. Archive SHA-256: `0cad42752ad4989f7fc07a1b8ab05c0bf6d49a26a4bb8a9dfde1e9bd1f52d23a`. It is ad-hoc signed and not Apple-notarized.

## Doodle Rally — Cat Racers 1.4.0

The title now presents **Cat Racers**, **Minecraft Racing**, **Garage**, and **Options**, in that order. The racer and course picks remain inside each race mode. Garage continues as a secondary animated racer showcase with stats and a route to course choice; it does not yet offer kart customization.

The item set now includes Purrquake, Feather Fan, Treat Trail, and Pawfect Parry alongside Flying Fish, Yarn Ball, Catnip Turbo, and Bubble Shield. Purrquake sends two bright expanding road-level rings and lightly slows nearby rivals; Bubble Shield blocks it. Feather Fan launches three large hop-over feathers in a forward spread. Treat Trail drops a glowing bone biscuit with a paw icing mark that unshielded AI actively chases; contact briefly slows them while sniffing. Pawfect Parry opens a brief timing window that reflects Flying Fish or Yarn Ball back at the attacker, and the AI holds it until a nearby threat. Every item has its own HUD mark, 3D visual, and sound cue. Nearby Feather, Treat, and Yarn traps also use distinct minimap pins, keeping their positions readable when the race pack occludes the road model. Counterplay stays distinct: hop road traps, hold Bubble Shield for broad defense, or time Pawfect Parry precisely.

The Universal macOS app is `builds/Doodle Rally 1.4.0.app`; the playable archive is `Doodle_Rally_1.4.0_Mac.zip` beside this repository. All **889 functional checks** passed, along with six course/mode builds and three temporal collision replays with zero violations. The packaged app passed **38 native release cases**, each with a fresh 1280×800 capture. All four new item scenes were exercised in the packaged game; Feather Fan and Treat Trail also verify their individual road meshes and nearby minimap threat markers. Screenshots and per-case logs are in `screenshots/1.4.0/` and `docs/test-results/1.4.0/`. The app signature and ZIP archive integrity passed; the app is locally ad-hoc signed and not Apple-notarized. Archive SHA-256: `d687c85ad6f2b9afded4549be77b63b4a6d62e6a13ef688463e0eb5e4d9ed18c`.

## Doodle Rally — Cat Racers 1.3.8

The title menu now focuses on the next meaningful choice: start Cat Racers or Minecraft Racing, open the shared Garage, or change Options. Character Select and Track Select no longer appear as duplicate shortcuts; both modes still open racer choice and then course choice in sequence.

The Universal Mac app is `builds/Doodle Rally 1.3.8.app`, with `Doodle_Rally_1.3.8_Mac.zip` beside the repository. All seven source suites passed **861 counted functional checks**, six course/mode world builds, and three temporal collision replays with zero assertion violations. The packaged app passed **34 native cases**. Fresh captures and logs are in `screenshots/1.3.8/` and `docs/test-results/1.3.8/`. The app is locally ad-hoc signed and not Apple-notarized.

## Doodle Rally — Cat Racers 1.3.7

The current Universal Mac build is `builds/Doodle Rally 1.3.7.app`; its playable ZIP is `Doodle_Rally_1.3.7_Mac.zip` beside the repository. The export uses Godot 4.7.2 and contains the latest rear-fur shading and course-landmark updates. Desktop Dojo's distant mountains, wider rail rhythm, pencil-pit, and ruler gates are visible in the native driving capture. Glitch Core retains its neon skyline presentation.

The source checks passed: **863 counted functional checks** across race simulation, menus, racer assets and selection, integration, and audio; six cat/Minecraft course builds; and three temporal collision replays with zero assertion violations. The packaged app passed **34 native cases**, including every selected cat, three turntable phases, course and Garage screens, both rosters, and four 12-second drives. All four drive samples measured a 16.67 ms median frame interval; p95 values ranged from 16.67 to 16.81 ms. Screenshots and logs are in `screenshots/1.3.7/` and `docs/test-results/1.3.7/`. The app is locally ad-hoc signed and not Apple-notarized.

**Doodle Rally — Cat Racers 1.3.6** uses the supplied 1024×1024 transparent turntable views for every cat. Character Select keeps one image per card and directly swaps only the selected racer's 16 frames in order, completing a six-second stepped 2D turntable loop. Reduced Motion holds the front view. All 128 project frames match the supplied pack byte-for-byte.

The Desktop Dojo video exposed one remaining flicker source: the paper sheet and wooden deck shared an exactly coplanar top surface. The deck top is now at y=2.8 and the sheet top at y=3.0; the existing removal of the shallow-angle graph-paper strips remains in place. The project regression checks this 0.2 m clearance. The native 12-second Desktop Dojo drive completed and reported 8.465 ms median / 9.662 ms p95 frame intervals; the fresh capture is `screenshots/1.3.6/drive_desktop_dojo.png`.

The playable Universal app is `builds/Doodle Rally 1.3.6.app`; its ZIP is `Doodle_Rally_1.3.6_Mac.zip` beside this repository. The app uses the existing Godot 4.7.2 Universal runtime with the newly exported 1.3.6 project pack, updated bundle version, and local ad-hoc signature. It passed **34 native packaged-app cases**, including all eight selected-cat screens, three spin phases, all courses, and four 12-second drives. The seven source suites, six course/mode world builds, and three temporal collision replays passed. Verification logs and screenshots are in `docs/test-results/1.3.6/` and `screenshots/1.3.6/`. The app is locally signed, not Apple-notarized.

**Doodle Rally — Cat Racers 1.3.3** integrates the supplied eight-character core asset pack. Character Select uses each individual normalized transparent cutout and portrait, with Zizi and Mak-Doong centered. The Garage plays every racer’s numbered idle, drive, boost, and brake sequences and displays Shared_VFX on separate layers. The race HUD uses core portraits. Previous sheet-derived front crops and cat HUD portraits were removed; Track Select retains its required rear-view cutouts, while playable racing remains the existing full 3D system.

The Universal app is `builds/Doodle Rally 1.3.3.app`, packaged as `Doodle_Rally_1.3.3_Mac.zip` beside this repository. Godot 4.7.2 imports the unchanged PNGs losslessly with mipmaps, premultiplied alpha, and alpha-border repair. Source verification passed **566 functional checks**, six course/mode builds, and three temporal collision replays. The packaged app passed **24 native launch, menu, Garage, race, driving, and results cases**; all 24 screenshots were freshly captured at 1280×800. ZIP CRC and SHA-256 comparisons confirm **147 unchanged PNGs** from the supplied pack. The app signature and distribution ZIP integrity passed. Evidence and screenshots are in `docs/test-results/1.3.3/` and `screenshots/1.3.3/`. The app is locally signed, not Apple-notarized.

## Previous 1.3.2 verification

**Doodle Rally — Cat Racers 1.3.2** adds the animated course-selection lineup and visible Easy, Medium, and Hard difficulty choices. The current Universal app is **builds/Doodle Rally 1.3.2.app**, packaged as **Doodle_Rally_1.3.2_Mac.zip** in the parent output directory. Easy retains the former default rival pace and player handling. Medium and Hard progressively strengthen rival pacing, acceleration, catch-up, and item use. The selected difficulty persists and keeps personal-best records separate.

On Track Select, the rear-facing cats gently sway their visible tails and tilt their heads toward the highlighted course. The motion is confined to each illustration, and Reduced Motion disables the idle tail sway. The deterministic three-course replay shows increasing rival pressure from Easy through Hard on every course. Evidence is in `docs/test-results/1.3.2/`; native captures are in `screenshots/1.3.2/`. The 1.3.2 app is locally signed rather than Apple-notarized.

All **346 functional checks**, six course/mode builds, and three temporal collision replays passed. The scripted difficulty replay passed on all three courses. The final signed app passed **22 native launch, menu, race, driving, and results cases**, including Hard Track Select and Hard Block Quarry; its 22 screenshots were freshly captured from the final package. The app's signature and ZIP integrity both verified. These checks establish reproducible behavior and a balance trend; race outcomes still depend on the player's driving, items, and collisions.

## Previous 1.3.1 verification

**Doodle Rally — Cat Racers 1.3.1** improves race smoothness on macOS. Its Universal app is **builds/Doodle Rally 1.3.1.app**, packaged as **Doodle_Rally_1.3.1_Mac.zip** in the parent output directory.

The race now defaults to **Smooth motion** in Options. It uses FSR 1 spatial upscaling for the 3D scene, two directional-shadow cascades, and less expensive ambient lighting; the HUD remains at full resolution. The 3D scale adjusts when the game window changes size. Scenery batches are divided into nearby spatial tiles so unseen props can be culled. **Balanced** and **Full detail** retain higher rendering quality when the Mac can sustain it. Kart simulation remains at a fixed 60 Hz with interpolated render transforms.

On an Apple M1, the native eight-racer Block Quarry sample measured **22.706 → 14.289 ms median** at 1280×800, and **32.566 → 18.283 ms median** at 1920×1080, comparing Full detail with Smooth motion. This is approximately **44 → 70 fps** and **31 → 55 fps** by median frame time. The p95 values were **23.671 → 17.781 ms** and **34.614 → 20.021 ms**. Each short run measured 180 rendered frames after 60 warm-up frames. Results vary with track, race position, hardware, window size, and system load; this is not a guaranteed frame rate. Logs are in `docs/test-results/1.3.1/render-*.log`.

All **331 functional checks** and three temporal collision replays passed. The signed 1.3.1 app passed **20 native launch, screen, and driving cases**, including all tracks and both rosters. The 12-second packaged cat drive recorded **12.5 ms median / 16.7 ms p95** frame intervals, and Mak-Doong recorded **12.5 ms / 18.1 ms**; these are short samples. Export, regression, native case, and benchmark logs are in `docs/test-results/1.3.1/`. Native screenshots are in `screenshots/1.3.1/`. The app remains locally signed rather than Apple-notarized.

## Previous 1.3.0 verification

**Doodle Rally — Cat Racers 1.3.0** updates Zizi and Mak-Doong, the character lineup, alpine rendering, and the launch sequence. The Universal Mac app is **builds/Doodle Rally 1.3.app**, packaged as **Doodle_Rally_1.3_Mac.zip**. Earlier builds and their evidence are preserved separately.

## What changed

- **Zizi**, slot 0: black face, black nose, white chin, white chest and paws, yellow-green eyes. **Mak-Doong**, slot 6: photo-guided black/burnt-orange/white calico markings, black chin, white chest and paws, and a floating gold halo. Names now agree across selection, Garage, standings and results. Existing saved slots and driving statistics remain compatible.
- Larger sculpted kitten faces, integrated cheeks and muzzle, cupped ears, curved whiskers, radial irises and denser opaque fur. HUD portraits come from these same models. Fine groom detail uses a smaller silhouette-focused mesh, a cheap opaque shader, and distance culling; the solid cat body and head remain opaque. Mak-Doong’s halo is tilted slightly so it reads as an oval in the front-facing lineup.
- One shared 3D lineup with higher-resolution antialiasing replaces the separate character thumbnails. Native selection cards, player marker, labels, keyboard, mouse and controller navigation remain interactive. Hidden previews stop rendering and animating during a race. Track selection includes the selected racer in the rear-facing lineup.
- The character display order now places Zizi and Mak-Doong in the two middle slots. Pumpkin has a russet-and-cream pattern distinct from Biscuit, while the iris lenses use a shallow, lower-gloss material so the cats keep the soft illustrated look of the reference.
- Mak-Doong's calico mask now continues over the crown and back of the head with broad black, ginger and white patches, so the chase camera shows the same identity as the front-facing menu model instead of random circular spots.
- Kart transforms and the chase camera use the same interpolated physics distance and a smoothed aim target, reducing render-rate steering and yaw stepping without changing simulation collision timing.
- The three course soundtracks are regenerated as evolving 64-bar mixes lasting roughly 118, 126 and 132 seconds. Their final 0.9 seconds are crossfaded into the opening, and runtime loop endpoints use the decoded stream duration so compressed imports never cut the music short.
- Forward+ Metal rendering, revised limestone cliffs and cat tunnel, layered pine boughs, greenery, flowing waterfalls and updated lighting. Racing uses 2× MSAA; menu previews retain 4× MSAA and supersampling. Expensive effects were checked on Apple M1; final renderer measurements are recorded below.
- The supplied **BenJam Games** logo appears once at launch, fades in, holds, and opens the title menu after approximately **2.05 seconds**. Any key, click or controller button skips it; the skip event is consumed before menu input begins.
- The supplied Luna, Milo, Biscuit, Mochi and Pumpkin asset sheets now have transparent front-left stage crops and matching portrait crops used by Character Select and Garage. Zizi and Mak-Doong use the same high-resolution presentation path, with Mak-Doong's halo, broad calico mask, and cleaned rear alpha retained. Nori is the eighth playable cat, replacing the prior Shadow slot; the roster is Zizi, Luna, Milo, Biscuit, Mochi, Pumpkin, Mak-Doong, and Nori.
- Character Select uses aspect-preserving, bilinear-mipmapped presentation sprites so ears, whiskers, kart bodies, and wheels stay centered without the earlier dark matte fringe. Desktop Dojo's paper grid was removed because its shallow-angle strips shimmered outside the road; the textured sheet, lifted stationery props, and mipmapped panorama now remain stable as the chase camera moves.
- Collision half-width increases to **1.70 m** to enclose the enlarged characters' animated lean envelope; half-length remains **2.02 m**. The previous solid contact and camera protections remain active. QA captures explicitly request a render frame so an inactive macOS window cannot hang waiting for automatic redraw.

## Verification

- **327 functional checks passed**: 185 simulation/save, 25 menu, 80 roster projection/identity/selection, 28 integration, and 9 soundtrack checks. Integration covers automatic splash completion and skip without clicking through for keyboard, mouse and controller input; soundtrack checks load all three imported WAVs and verify their full durations.
- All **six course/mode combinations** built successfully. Three-lap simulated drives completed each course with zero fence impacts.
- **2,160 temporal collision states** sampled across three replays at 120 Hz: straight cat traffic, cats on the Quarry's sharpest curve, and Minecraft traffic on that curve. Rear contact, side contact, crowded barriers, boost, stun and hopping produced zero projected mesh overlap, opacity/visibility violations, camera intrusion or near-plane violations. These are headless geometry/state checks; ordinary rival occlusion can still occur.
- Evidence: `docs/test-results/1.3/regression.log` and `collision_*.json`.

- **19 native release cases passed**: studio logo, automatic launch transition, title, both custom-cat selections, Minecraft selection, track selection, both custom-cat Garage views, both custom-cat Quarry race views, Desktop Dojo, Glitch Core, Minecraft racing, three 12-second drives, and both custom-cat results. Every case wrote a fresh 1280×800 screenshot and confirmed the requested character in the app’s QA state. Evidence: `native-release.log` and `release-*.log` in `docs/test-results/1.3/`.
- The final visual review raised and shortened overhead pennants to keep the chase-camera sightline clear. All six world builds were rechecked; the four affected native race views were recaptured successfully from the rebuilt app. Evidence: `world-final.log` and `native-final-scenery.log`.
- The **arm64 + x86_64 Universal** app exported as **1.3.0**, build **4**, and passed local signing verification. Evidence: `docs/test-results/1.3/export.log`. New native screenshots are in `screenshots/1.3/`; the eight model review images are in its `characters/` folder.

At **1280 × 800 on Apple M1**, a short full eight-racer native render sample recorded **27.008 ms median / 30.827 ms p95**, with 264 confirmed rendered frames (180 measured after warm-up). It follows the normal track-menu launch route and includes simulation, camera, HUD and scenery. This is approximately 37 fps at the median, not a sustained or all-hardware benchmark. The harness fixes the measured viewport dimensions and uses ordinary automatic rendering, counting `frame_post_draw` signals. Evidence: `docs/test-results/1.3/render-benchmark-final.log`; reproducible harness: `game/tests/benchmark_render.gd` with `-- --qa --automatic`.

Earlier manual-force-draw samples include extra waiting and do not represent normal gameplay frame rate. One earlier automatic harness run completed its measured frames and then crashed during engine shutdown; the harness now disconnects its render callback and releases the scene before shutdown. The final harness exits cleanly. All 19 packaged-app launch/quit cases exited cleanly; their checks are listed above.

## Rebuild

Use Godot **4.7.2** with matching macOS export templates:

```sh
python3 tools/test.py --godot /path/to/Godot.app/Contents/MacOS/Godot
python3 tools/export_mac.py --godot /path/to/Godot.app/Contents/MacOS/Godot --template /path/to/macos.zip
python3 tools/test_release.py
```

The native runner exercises both custom cats, Minecraft, all tracks, Garage, results, launch screens and three 12-second drives, using isolated preferences. Generated apps and temporary telemetry are excluded from source control.

The game remains single-player. The reference images are cinematic illustrations; this update improves the playable models and scenery, but does not reproduce their full fur density, environmental detail or offline-rendered image quality. The app is signed locally, not Apple-notarized. Intel hardware, physical controller hardware/rumble, external displays and long-session performance remain untested. Original pet photographs are excluded from the app and distributable source. Asset provenance is in `docs/ASSET_PROVENANCE.md`; prior verification is archived in `docs/releases/1.1.md` and `docs/releases/1.2.md`.
