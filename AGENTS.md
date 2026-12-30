# Doodle Rally

The shipping game is in `game/` and uses Godot 4.7.2. Keep the race simulation, player indices and illustrated selection art independent of experiments in race geometry. The studio comparison uses 1.6.3 as its baseline. The shipping 1.7.0 roster uses the revised Zizi-style models.

For art work, see [the production guide](docs/STUDIO.md) and [the local comparison viewer](docs/studio.html). Project skills live in `.agents/skills/`.

- Use `rally-angelo-driver` for sculpting and rigid animation links.
- Use `rally-kart` for parameterized vehicles and paint.
- Use `rally-sculta-world` for scenery, culling and material batches.
- Use `rally-art-qa` for import, optimization, image review and benchmarks.

Keep editable assets in `art/source`, separate from packed game resources. Preserve hand-edited scenes when regenerating. Never place personal photos in the game, export, logs or shared project. Use local background tools for these assets.

Run `python3 tools/art/build.py --source check` with GODOT set for art changes. Follow it with `python3 tools/test.py --godot "$GODOT"` and the affected render cases. Save new review evidence under a distinct label so historical results remain comparable.
