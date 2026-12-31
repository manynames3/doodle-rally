# Doodle Rally — Cat Racers

**Doodle Rally** is a Godot kart racer for macOS, Windows and Linux. Pick a cat or a Block Racer and drift through 15 tracks across five cups. Race seven rivals, chase your own ghost in a time trial or share the screen with up to four players.

**[Download 2.0.0](https://github.com/manynames3/doodle-rally/releases/tag/v2.0.0)** · [Release notes](docs/releases/2.0.0.md) · [Controls](#controls)

Sharing a keyboard? Press **Esc** or **Start** during a race. The pause screen shows each player's current bindings side by side, including any keys you changed.

## Track Adventure in 2.0.0

All 15 courses now have distinct routes. Each has two opening ramps, a raised shortcut and a final-lap jump.

- Follow the checkered flags to a ramp. Approach at speed, tap Drift in the air for a trick and straighten the kart before landing for a turbo. On touchscreens the Drift button changes to Trick in flight.
- Fly through the gold cat-ear ring to earn one boost charge. A clean landing after a ring gives the longest turbo.
- Enter the blue lane at the start of the raised bridge. Stay between its stripes for an exit boost, or keep to the lower road to pick up a boost strip before the bridge.
- Watch for moving obstacle markers. Bubble Shield absorbs an impact. Lap two adds a crossing on the lower road and the last lap opens a red ramp over a new obstacle. Split-screen players share the course changes.
- Time trials on these roads start a separate set of times and ghosts. Previous trial results still count toward earned stars and paint.

## Race day in 1.8.0

![Desktop Dojo with the new race HUD and illustrated track signs](screenshots/1.8.0/desktop-dojo.png)

Check the distances beside your portrait to see who is closing in. Release your drift when the bars beside the kart fill. Gold earns a super drift. Each item now shows its action and the control to use it.

## Rally Club

[See the new race goals and paint rewards](screenshots/studio/club/overview.png) · [Compare the menus and HUD](screenshots/studio/club/before-after.png) · [View the eight racers](art/preview/zizi-style/lineup.png)

Each of the 15 tracks offers three stars per roster. Finish on the podium at any difficulty, complete the displayed skill goal in one solo race or cup round, and beat or match the three-lap target in Time Trial. These can come from separate runs. Earlier podiums and trial records count.

Follow a fast rival in the same lane for one second to get a slipstream boost. Watch the blue slipstream meter beside your kart. A gold drift charge counts toward super drift goals. Clean laps allow kart contact, but hitting a fence, taking a course hazard hit or resetting breaks the streak for that lap.

Earn 5, 20 or 45 stars in one roster to unlock Lagoon, Berry Pop or Aurora for either roster. In the garage, use Q and E or the controller bumpers to preview and equip an unlocked paint. Local multiplayer still awards cup trophies, with individual stars reserved for solo play.

## Screenshots

![Slipstream boost, trial splits, cup standings and a garage paint preview](screenshots/studio/club/overview.png)


1.6.0, 1920×1080, from the game's own Forward+ renderer ([all store screenshots](store/screenshots/)):

<table>
  <tr>
    <td><img src="store/screenshots/02_quarry_race.jpg" alt="Block Quarry race" width="320"></td>
    <td><img src="store/screenshots/03_split_screen_race.jpg" alt="Two-player split-screen on Pinecone Pass" width="320"></td>
    <td><img src="store/screenshots/04_glitch_race.jpg" alt="Glitch Core race in the neon city" width="320"></td>
  </tr>
  <tr>
    <td><img src="store/screenshots/06_time_trial_race.jpg" alt="Time trial on Lakeside Sweep" width="320"></td>
    <td><img src="store/screenshots/08_packet_drift_race.jpg" alt="Packet Drift, a new neon layout" width="320"></td>
    <td><img src="store/screenshots/14_zizi_garage.jpg" alt="Garage with earnable paints" width="320"></td>
  </tr>
</table>

The 1.5.0 review gallery follows. The visual review gallery is in [docs/SCREENSHOTS.md](docs/SCREENSHOTS.md). All captures are 1280×800.

<table>
  <tr>
    <td><img src="screenshots/1.5.0/intro.png" alt="Title menu with Cat Racers and Block Racers as the first two choices" width="320"></td>
    <td><img src="screenshots/1.5.0/character_select.png" alt="Character Select with the selected 16-view Zizi artwork" width="320"></td>
    <td><img src="screenshots/1.5.0/track_select.png" alt="Track Select with Easy, Medium, Hard and the three-race Cup" width="320"></td>
  </tr>
  <tr>
    <td><img src="screenshots/1.5.0/quarry_race.png" alt="Block Quarry race" width="320"></td>
    <td><img src="screenshots/1.5.0/desktop_race.png" alt="Desktop Dojo race on the graph-paper desk" width="320"></td>
    <td><img src="screenshots/1.5.0/glitch_race.png" alt="Glitch Core race with neon city vista" width="320"></td>
  </tr>
  <tr>
    <td><img src="screenshots/1.5.0/purrquake_race.png" alt="Purrquake expanding close-range shockwave" width="320"></td>
    <td><img src="screenshots/1.5.0/pawfect_parry_race.png" alt="Pawfect Parry timing window around the kart" width="320"></td>
    <td><img src="screenshots/1.5.0/feather_fan_race.png" alt="Feather Fan leaves three hop-over hazards" width="320"></td>
  </tr>
  <tr>
    <td><img src="screenshots/1.5.0/treat_trail_race.png" alt="Treat Trail bait snack lures rivals into a slowdown" width="320"></td>
    <td><img src="screenshots/1.5.0/settings.png" alt="Options with separate master, music, and sound effects controls" width="320"></td>
  </tr>
  <tr>
    <td><img src="screenshots/1.5.0/block_racers_characters.png" alt="Block Racers character select with the eight original blocky drivers" width="320"></td>
    <td><img src="screenshots/1.5.0/cup_results.png" alt="Cup results after race one with the points table and next race" width="320"></td>
  </tr>
</table>

## How the game has grown

| Milestone | What changed |
| --- | --- |
| **1.1 · First playable Mac build** | Established the single-player kart-racing loop, three distinct course themes, rivals, items, and a native macOS app. |
| **1.2–1.3.0 · Character identity** | Refined the roster around photo-guided Zizi and Mak-Doong, carried their markings through selection, Garage, racing, standings, and results, and expanded the illustrated presentation. |
| **1.3.1–1.3.2 · Feel and competition** | Added Smooth Motion and graphics choices, interpolated rendering and scenery culling, then introduced Easy / Medium / Hard rivals and a living course-selection lineup. |
| **1.3.3 · Eight-cat art pack** | Integrated individual transparent sprites, portraits, animation frames, and separate effects for all eight cats while keeping the race renderer and controls intact. |
| **1.3.4–1.3.5 · Preview experiments** | Tested the selected-racer turntable presentation and refined its supplied artwork and selection layout. |
| **1.3.6 · High-resolution turntable** | Replaced the compressed rotating cutout with 16 supplied 1024×1024 views per cat, swapped one frame at a time over six seconds, and fixed Desktop Dojo's paper/deck depth overlap. |
| **1.3.7 · World and racer polish** | Improved rear-facing fur identity and racer shading. Desktop Dojo now has a quieter mountain horizon, hand-made pencil-pit landmarks, and playful ruler gates; Glitch Core keeps its neon city panorama. |
| **1.3.8 · A simpler start** | Removed duplicate Character Select and Track Select shortcuts from the title menu. Choose Cat Racers or Minecraft Racing first, then pick a racer and course in that mode's flow. |
| **1.4.0 · A clearer start, smarter items** | Put Cat Racers and Minecraft Racing first, followed by Garage and Options. Added Purrquake, the forward-spreading Feather Fan, Treat Trail's AI-baiting sniff trap, and the timing-based Pawfect Parry for more tactical choices and counterplay. |
| **1.4.1 · A livelier soundscape** | Replaced the shared music recipe with three course-specific 64-bar arrangements, rebuilt race cues with distinct synthesized timbres, added a responsive layered kart engine, crossfaded course changes, and separated the sound-effects slider from music volume. |
| **1.5.0 · Cup and a cleaner race view** | Added a three-race cup with points and a champion screen. Removed the fur strands that rendered as speckle, added a soft fur sheen, renamed the blocky mode to Block Racers with original drivers, cut scene triangles by 43 to 57 percent, restored Desktop Dojo's graph paper as a texture, shrank dust, and automated tests and Mac builds. |
| **1.6.0 · Content and couch** | A seaside theme and twelve new tracks (15 in all) in five cups with podium unlocks, split-screen for up to four players, time trial with ghost replays, key rebinding, PlayStation and Switch button labels, a menu theme and final-lap tempo lift, a wheel-strobe fix, and a Steam store kit. |
| [1.6.1](docs/releases/1.6.1.md) | New music and recorded impact sounds. |
| [1.6.2](docs/releases/1.6.2.md) | Updates to the menu, track selection and finish screen. |
| [1.6.3](docs/releases/1.6.3.md) | A pause-screen controls table that follows your current bindings. |
| [1.7.0](docs/releases/1.7.0.md) | Rally Club adds course stars, slipstream boosts, paint rewards and new race visuals. |
| [1.8.0](docs/releases/1.8.0.md) | Race Day adds rival gaps, illustrated item prompts, drift cues, new track signs and a podium celebration. |
| [2.0.0](docs/releases/2.0.0.md) | Track Adventure adds 15 distinct routes, aerial tricks, bridge shortcuts and moving obstacles. |

Each release keeps earlier screenshots and verification evidence in the versioned folders under [`screenshots/`](screenshots/) and [`docs/test-results/`](docs/test-results/). The current build record is [BUILD_STATUS.md](BUILD_STATUS.md); release notes are in [`docs/releases/`](docs/releases/).

## Play a desktop build

Choose the archive for your computer from the [2.0.0 release](https://github.com/manynames3/doodle-rally/releases/tag/v2.0.0). You can play without installing Godot.

| Platform | Download | Start |
| --- | --- | --- |
| macOS | `Doodle_Rally_2.0.0_Mac.zip` | Unzip and open the Doodle Rally app. The universal bundle supports Apple silicon and Intel. |
| Windows | `Doodle_Rally_2.0.0_Windows.zip` | Extract the folder and run `DoodleRally.exe`. |
| Linux | `Doodle_Rally_2.0.0_Linux.tar.gz` | Unpack the archive and run `DoodleRally.x86_64`. |

Windows and Linux require a Direct3D 12 or Vulkan capable graphics card. The [release notes](docs/releases/2.0.0.md) list physical PC and controller checks and Mac notarization as outstanding. See [the build guide](docs/RELEASING.md) for packaging details.

The title menu orders its choices as **Cat Racers**, **Block Racers**, **Garage**, and **Options**. Each mode opens its racer selection, followed by course selection and **Easy**, **Medium**, or **Hard** difficulty. Garage is a secondary animated racer showroom with stats and a shortcut to course choice; the mode flows remain the full racer-selection route. Easy keeps the previous default rival pace; Medium and Hard raise the competition. The BenJam Games logo appears briefly when the app launches and can be skipped with any key, click, or controller button.

## What is in the game

- Eight distinct cats: **Zizi** (the tuxedo hero with a white chin, chest, and paws), Luna, Milo, Biscuit, **Mochi**, Pumpkin, **Mak-Doong** (the calico with a golden halo), and Nori. Zizi and Mak-Doong sit together in the middle of Character Select. Their names, colors, patterns, portraits, rear views, Garage previews, standings, and results stay consistent.
- Eight blocky Block Racers drivers: Cubby, Pixel, Mossy, Shade, Grumble, Rattle, Oink, and Barter. Their block geometry and pixel faces are original procedural game assets.
- Fifteen tracks across the desk, alpine quarry, neon city and seaside settings, with reversed runs. Block Racers swaps in block scenery and drivers on every track.
- Five three-race **Cups**: Paw, Whisker, Tail, Zoomies and Seaside. Points for every finishing place, a points table between races and a champion screen. A podium in one cup unlocks the next; Track Select shows each road's map, your best finish and cup trophies.
- **Split-screen for up to four players** (Players on Character Select): two stacked views or a 2×2 grid, each with its own camera and HUD. Players one and two can share the keyboard (WASD and arrows); players three and four need a controller each.
- **Time trial** from Track Select: a solo run with no rivals or items. Your best run is saved and raced as a translucent ghost, with a live ahead/behind gap.
- Three lap races with seven AI rivals, selectable **Easy**, **Medium**, and **Hard** rival pacing, acceleration, braking, steering, drift hops, charged mini turbos, refillable boost, track boost pads, item boxes, barriers, minimap, speedometer, results, restart, and a Garage preview.
- The supplied Cat Racers core pack provides transparent selection sprites, portraits, animation frames, and separate effects for all eight cats. The Garage cycles each racer’s idle, drive, boost, and brake frames with dust, flame, and smoke on separate layers. Racing remains full 3D.
- Character Select uses one cat-and-kart image per racer. The focused racer swaps through 16 supplied 1024×1024 transparent views in order, completing one stepped 2D turntable loop every six seconds. It does not compress, crossfade, or overlay frames; Reduced Motion holds the front view. Source frames are in `game/assets/characters/turntable/`.
- On Cat Racers Track Select, the illustrated rear lineup gently sways its visible tails and leans its heads toward the highlighted course. Reduced Motion stops the idle tail movement.
- Eight tactical items reward different decisions: Flying Fish tags the nearest rival ahead; Yarn Ball is a hop-over road trap tossed to the side; Catnip Turbo gives a direct burst; Bubble Shield absorbs the next hit; Purrquake sends two expanding road-level pulses that lightly slow nearby rivals within 26 metres; Feather Fan launches three drifting hop-over feathers in a forward spread; Treat Trail drops a paw-shaped lure that draws unshielded AI rivals off-line and slows them while sniffing; and Pawfect Parry opens a brief timing window that reflects Flying Fish and Yarn Ball back at the attacker. Hop beats the road traps, Bubble Shield is the dependable defense, and Pawfect Parry rewards a well-timed counter. Each item has its own HUD mark, 3D effect, sound cue, and nearby road traps also show a distinct minimap warning pin so traffic cannot hide them. The game saves preferences and personal bests by course, difficulty, and roster.
- Three course-specific soundtracks now use distinct musical palettes: playful wooden percussion and mallets for Desktop Dojo, orchestral woodwind and brass colors for Block Quarry, and a driving neon synth pulse for Glitch Core. Each arrangement evolves over roughly two minutes, matches average loudness across courses, and rejoins its opening with a checked loop seam. Course changes fade between tracks, and race events briefly duck the music so pickups, hits, and item plays read clearly.
- Race sound effects use distinct layered cues for pickups, boosts, drift, impacts, laps, items, and each special ability. A textured engine loop rises with kart speed. Options has separate Master, Music, and Sound Effects levels so players can balance the mix.
- **Smooth motion** is the default graphics mode. It keeps the interface at full resolution while scaling the 3D race scene, reducing shadow work and grouping nearby scenery for culling. While racing, Smooth motion and Balanced adapt once a second: they sharpen toward native resolution when frames stay on budget and soften when frames run long, then settle. **Full detail** holds a fixed resolution with ambient shading and four shadow splits.
- Desktop Dojo keeps the paper tabletop above the wooden deck by a small fixed gap. The surfaces previously shared the same top plane and could z-fight as the chase camera moved; the thin paper-grid strips that shimmered at shallow angles are replaced by a mipmapped graph-paper texture.

## Controls

| Action | Keyboard | Controller |
| --- | --- | --- |
| Accelerate | W / ↑ | Right trigger |
| Brake | S / ↓ | Left trigger |
| Steer | A D / ← → | Left stick / D-pad |
| Hop and drift | Hold Space while steering | Hold LB / L1 while steering |
| Release drift for mini turbo | Release Space after charge | Release LB / L1 |
| Spend boost reserve | Shift | RB / R1 |
| Use item | E | X / Square |
| Recover to road center | R | Y / Triangle |
| Look behind | Hold C | Right stick click |
| Pause / resume | Esc | Start / Options |
| Fullscreen | F11 (or Fn–F11) | — |
| Select / back | Enter / Esc | A / B (Cross / Circle) |

Keys can be changed in **How to play** on the title menu. In split-screen, player one uses WASD, Space (drift), Q (boost), E (item); player two uses the arrows, `.` (drift), `/` (boost), `,` (item).

## Technology

| Layer | Stack |
| --- | --- |
| Engine | Godot **4.7.2**, GDScript, Forward+ renderer |
| Platform | macOS Universal build: Apple Silicon + Intel, Metal graphics driver |
| 3D | Procedural meshes with `SurfaceTool`, spatially grouped `MultiMeshInstance3D`, `ShaderMaterial`, `PanoramaSkyMaterial`, custom fur and water shaders; FSR 1 spatial upscaling |
| Game systems | Fixed 60 Hz simulation, interpolated render transforms, collision aware AI, deterministic course sampling, saved preferences |
| Interface | Godot `Control`, `CanvasLayer`, `TextureRect`, 1024px transparent PNG turntable frames, `Label3D`, custom Kalam and Barlow fonts |
| Audio | Godot `AudioStreamPlayer`, original Python/NumPy synthesized WAV music, engine, and 20 effects; independent master/music/effects levels; no external audio plugin |
| Verification | Godot headless QA, Python 3 test/export helpers, native Mac smoke captures |
| Distribution | Godot export presets for macOS (Universal `.app`), Windows and Linux, built and smoke tested by GitHub Actions |

No add ons, game account, network service, or .NET runtime is needed to run the game. The visual assets combine procedural geometry, supplied reference renderings, supplied individual core-pack sprites, retained rear-view cutouts, and generated menu art. Source and license notes are in [docs/ASSET_PROVENANCE.md](docs/ASSET_PROVENANCE.md).

## Build from source

Use standard Godot **4.7.2** with matching macOS export templates. Open `game/project.godot` and press F6/F5, or run the supplied checks:

```sh
python3 tools/test.py --godot /path/to/Godot.app/Contents/MacOS/Godot
python3 tools/export_mac.py --godot /path/to/Godot.app/Contents/MacOS/Godot --template /path/to/macos.zip
python3 tools/test_release.py
```

`tools/test.py` runs simulation, menu, roster, integration, world, course obstacle, audio, and collision checks. `tools/test_render.py` runs the release cases from source under Forward+ on macOS with Metal or Linux with Vulkan and xvfb. `game/tests/benchmark_difficulty.gd` replays all three difficulty levels on each course. `tools/test_release.py` launches the packaged app through the title, every selected-cat preview, track, Garage, race items, drive, and results screens and records fresh screenshots. The current verification record is [BUILD_STATUS.md](BUILD_STATUS.md), with release notes in [docs/releases/](docs/releases/). `tools/make_capsules.py` and `tools/make_trailer.py` rebuild the Steam capsules and trailer in `store/`.

Preferences are stored in Godot's separate **Doodle Rally Cat Racers** application data folder as `rally_3d.cfg`. The app does not read or change the original game's settings. Generated app bundles and temporary telemetry are excluded from the source repository.
