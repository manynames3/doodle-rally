# Doodle Rally — Cat Racers · store page kit

Everything here is ready to paste into Steam (or itch.io). Capsule art is in
`store/capsules/` (rebuild with `python3 tools/make_capsules.py`). The trailer
is built with `tools/make_trailer.py`. The 1920×1080 screenshots in
`store/screenshots/` come from `tools/test_render.py --size 1920x1080`, which
runs the game's own Forward+ renderer.

## Short description (Steam: 300 characters max)

Eight cats, fifteen tracks, one very loud catnip turbo. Drift through a desk
dojo, an alpine quarry, a neon city and a sunny seaside in a bright arcade kart
racer. Race the cups solo, beat your own ghost, or go head to head in up to
four-player split-screen.

## About this game

**Doodle Rally — Cat Racers** is a cheerful arcade kart racer starring eight
cats with their own handling: the all-rounder, the speedster, the drifter, the
trickster and more.

- **15 tracks, 5 cups.** Desk-sized speedways, a sunny seaside causeway, alpine quarries with waterfalls
  and rope bridges, and a neon city at night. Win a podium to open the next cup,
  then take on the Seaside Cup and the Zoomies Cup's reversed runs.
- **8 items with a twist.** Flying fish, yarn balls, catnip turbo, bubble
  shields, the Purrquake, Feather Fan, Treat Trail, and Pawfect Parry to bounce
  an attack back at its sender.
- **Drift and boost.** Hold a drift for a mini-turbo, chain boost strips, and
  spend Paw Power when you need it.
- **Couch split-screen.** Up to four players: two can share one keyboard,
  or everyone grabs a controller.
- **Time trial ghosts.** Your best run on every track is saved and raced as a
  ghost, with a live ahead/behind readout.
- **Block Racers.** Swap the cats for a blocky crew on the same tracks.
- **Play your way.** Three difficulties, auto-accelerate, reduced motion,
  rebindable keys, and Xbox, PlayStation and Switch Pro controller support.

## Suggested tags

Racing, Arcade, Kart Racing, Cute, Cats, Local Multiplayer, Split Screen,
Family Friendly, Colorful, Casual, Controller, Singleplayer.

## System requirements (minimum, unverified on real hardware)

| | Windows | macOS | Linux |
|---|---|---|---|
| OS | Windows 10 64-bit | macOS 11 (Intel), macOS 13 (Apple silicon) | Recent 64-bit distribution |
| Graphics | Direct3D 12 or Vulkan 1.0 GPU | Metal GPU | Vulkan 1.0 GPU |
| Memory | 4 GB | 4 GB | 4 GB |
| Storage | 500 MB | 500 MB | 500 MB |

Confirm these on a real mid-range PC and an M1 Mac before publishing; the
builds have only been run on hosted CI machines.

## Pricing

$9.99 base price, with a 10–15% launch discount, fits the content (15 tracks,
split-screen, time trial) against similar indie kart racers. Regional pricing:
use Steam's recommended conversions.

## Before you submit — checks only you can do

1. **AI-generated content disclosure.** The menu backgrounds, course postcards,
   title key art (and so the capsules), and several material textures were made
   with an image-generation tool (see `docs/ASSET_PROVENANCE.md`). Steam's
   content survey requires declaring pre-generated AI content. Answer it
   accurately, or replace those images with commissioned art.
2. **Block Racers mode.** Keep its store copy and art clearly original (no
   references to other block-building games), as above.
3. **Licence.** The repository has no licence yet. Choose one (or keep it
   proprietary) before publishing.
4. **Mac notarization.** Add the Developer ID secrets listed in
   `docs/RELEASING.md`, or Mac players will see a Gatekeeper warning.
5. **Steamworks.** The $100 app fee, store page review (allow a few business
   days), and a build upload via SteamPipe. The game does not yet use the
   Steamworks SDK, so Steam achievements are not wired up. Cloud saves work
   without the SDK: in Steamworks, enable **Steam Auto-Cloud** for the save
   folder. Godot keeps it in the user data folder for the app name
   "Doodle Rally Cat Racers" (`~/Library/Application Support/` on Mac,
   `%APPDATA%` on Windows, `~/.local/share/` on Linux): `rally_3d.cfg` and
   the `ghost_*.bin` files.
6. **Library hero.** `library_hero.png` is upscaled from 1672-pixel key art.
   Replace it with a native 3840×1240 render before launch.
