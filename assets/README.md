# assets/

Nothing here yet — the game is placeholder art on purpose.

Where real assets plug in:

* `sprites/` — region discs, the virus mascot (one per evolution tier:
  Hatchling / Pest / Plague / Apex), weather icons. The map is currently drawn
  with primitives in `scripts/ui/map_view.gd`; region positions and radii already
  come from `data/regions.json`, so swapping `_draw()` for `TextureRect` nodes is
  a local change.
* `audio/` — `scripts/autoload/audio.gd` synthesises square-wave blips at
  runtime. Drop `.ogg` files here and have `_play()` look up a stream instead.
* `fonts/` — the project uses Godot's default font with theme font-size
  overrides. Add a pixel font here and set it as the project theme default.
