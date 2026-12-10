# Plague Inc-ish

*Plague Inc meets BitLife.* You are a named virus. Each month you pick an event
choice or an evolution, the world spreads you around a stylised map, and a global
cure effort grinds towards 100% whether you like it or not. Every run ends. The
only question is your **legacy score**.

**Godot 4.7** (project features pinned to `4.7`), GDScript only. 960x540 design
canvas, `canvas_items` stretch with a locked 16:9 aspect, GL Compatibility
renderer.

The canvas is a **design space, not a pixel budget**: with `canvas_items`
stretching, text and the code-drawn map render at the window's real resolution,
so the HUD is sharp at 1440p instead of being upscaled blocks. If you later want
hard pixel-art scaling (chunky sprites, integer multiples), switch
`display/window/stretch/mode` to `viewport`, add `scale_mode="integer"`, and
halve the type scale in `scripts/ui/ui_kit.gd`.

Nothing in the project uses deprecated 4.x APIs, and the only places that touch
Variant-returning helpers avoid `:=` type inference, so it builds clean under
4.7's stricter GDScript warnings.

---

## Run it

Open the folder in Godot 4 (`project.godot`) and press F5, or from a terminal:

```
"C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Users\Dezra\Documents\YEAR3_programming\game dev\plague"
```

If the Godot binary lives somewhere else, point at yours. **Open the project in
the editor once before using the terminal-only commands** — that generates the
import cache (`.godot/`) that the global script classes are registered in.

### Controls

| Input | Action |
|---|---|
| Mouse | Pick a card choice / evolution |
| Mouse over map | Region readout (population, infected, dead, weather) |
| Click region | Pin its readout |
| `F1` | Toggle the debug panel (seed, stats, cure rate, turn report) |
| `Esc` | Back to menu |

---

## Headless balance simulator

Plays many seeded games with random choices and prints average run length, score,
spread, and how runs end:

```
godot --headless --path . -s res://tests/headless_sim.gd
godot --headless --path . -s res://tests/headless_sim.gd -- 500
```

Target from the design spec: **~40–60 turns per run**. If average turns are much
lower, raise `cure_base_rate`'s inverse (lower the rate) or lower
`awareness_*` growth; if runs drag, raise `cure_base_rate`.

---

## Folder structure

```
project.godot            960x540 canvas, canvas_items stretch, GL Compat
data/                    ALL tunable content -- no code changes needed
  balance.json           every number the player can feel
  regions.json           ~21 regions: pop, wealth, climate, links, map coords
  events.json            event deck (conditions, weights, choices, effects)
  upgrades.json          evolution cards (tier gate, weights, effects)
  origins.json           starting origins + pathogen types
scenes/                  one thin scene per screen (root Control + script)
scripts/
  autoload/              game_state.gd, save_system.gd, audio.gd
  content/               content_db, event_deck, upgrade_pool  (JSON loaders)
  sim/                   region, world, weather, cure, spread, virus, run,
                         scoring, headline   -- PURE, no nodes, headless-safe
  ui/                    one small script per screen + ui_kit palette helpers
  ui/effects.gd          juice overlay: sparks, rings, floating text, flash, shake
  ui/motion.gd           tween helpers (pop in, punch, fade, stagger, count up)
  util/fmt.gd            number formatting (1.2M, 3.4B)
tests/headless_sim.gd    balance simulator
tests/ui_smoke.gd        drives a full run through the real screens (needs a window)
assets/                  drop real sprites/audio here later
```

### The one architectural rule

`scripts/sim/` never imports a node, scene, or autoload. `Run` is the whole game
as a plain object; the UI reads it and calls `Run.choose(index)`. That is why the
headless simulator can run 500 games without a window.

```
UI (scripts/ui/*)  --- reads --->  Run  ---->  World / Virus / CureEffort / EventDeck
                                     |
                              RandomNumberGenerator  (one per run, seeded)
```

Every random draw in a run goes through `Run.rng`, so **the same seed always
produces the same run**. The seed is shown in the top bar and saved to the
leaderboard.

---

## Tuning

Everything is in `data/balance.json`:

| Key | Effect |
|---|---|
| `base_contact_rate`, `recovery_rate`, `severity_death_rate` | core SIR shape |
| `spread_pressure`, `connection_multipliers` | how fast it jumps the graph |
| `weather_chance`, `weather_table` | how often/how much weather bends spread |
| `cure_base_rate`, `cure_*_weight` | how fast the cure wins |
| `delay_decay` | diminishing returns on curing delays (lower = harsher) |
| `tier_thresholds` | Hatchling → Pest → Plague → Apex |
| `upgrade_interval` | turns between evolution offers |
| `score.*` | legacy scoring weights |
| `milestones` | flat bonus list |

---

## Game feel (the "juice" layer)

All cosmetic, all on the UI side -- the simulation never knows it exists.

`Run.choose()` returns a small report (effects applied, gamble outcome, new
regions seeded, tier-up, milestones, cure/infected/death deltas). The game screen
turns that into:

| What happened | What you see |
|---|---|
| Any stat change | Floating chips above the stats line (`INFECT +0.06`, `CURE DELAY`, ...) |
| Gamble won / lost | Gold spark burst + fanfare, or red flash + shake + thud |
| New region seeded | Expanding ring and sparks on the map, `whoosh` |
| Cure phase change | Coloured flash, shake, alarm sting, phase toast |
| Tier-up | Confetti from the mascot, `EVOLVED` toast, screen shake, mascot punch |
| Milestone | Gold `MILESTONE` toast with its point value, confetti, coin sound |
| Cure delay applied | The cure bar is knocked backwards while the fill chases it |

`scripts/ui/effects.gd` is a single full-screen overlay that draws every
transient effect (particles, rings, floating text, flash, screen shake) from
primitives, so it needs no art. `scripts/ui/motion.gd` holds the tween helpers.
`GameState` owns the fade between scenes; `UIKit.button()` gives every button the
same hover swell, press squash and click blip.

---

## Adding content

* **Event**: append to `data/events.json`. Conditions: `min_turn`, `max_turn`,
  `min_infected`, `max_infected`, `min_dead`, `max_dead`, `min_regions`,
  `max_regions`, `min_awareness`, `max_awareness`, `min_tier`, `max_tier`,
  `phase`. `{region}` in text is replaced at draw time. A choice may carry a
  `gamble` block (`chance`, `success`, `fail`, `success_result`,
  `fail_result`) instead of flat `effects`.
* **Effect keys**: `infectivity`, `severity`, `stealth`, `heat_tol`, `cold_tol`,
  `humidity_pref`, `humidity_tol`, `cure_delay`, `awareness`, `infect_random`,
  `infect_origin`, `kill_random`.
* **Upgrade**: append to `data/upgrades.json`. Set `"meta": true` to make it a
  Lab unlock instead of always in the pool.
* **Region**: append to `data/regions.json` with `map_x`/`map_y` inside 480x150
  and connections to existing ids. Everything else adapts.

## Swapping in real art

* Sprites: replace `MapView._draw()` (region discs, weather icons) with
  `TextureRect`/`Sprite2D` nodes; the region data already carries `map_pos` and
  radius. The virus mascot per tier hooks in at `GameState.run.virus.tier`.
* Audio: `scripts/autoload/audio.gd` generates square-wave blips at runtime.
  Drop `.ogg` files in `assets/audio/` and have `_play()` look them up instead of
  synthesising.
* Fonts: add a pixel font in `assets/fonts/` and set it as the project theme
  default; all text uses theme font-size overrides already.

---

## What's implemented

| Spec milestone | Where |
|---|---|
| 1. Setup + pixel display + menu | `project.godot`, `scenes/main_menu.tscn` |
| 2. Region data + clickable map | `data/regions.json`, `scripts/ui/map_view.gd` |
| 3. Turn loop, SIR spread, weather | `scripts/sim/{run,spread,weather}.gd` |
| 4. Cure bar + 4 phases | `scripts/sim/cure.gd`, bar in `scripts/ui/game.gd` |
| 5. Event deck + choice UI + ticker | `data/events.json`, `event_deck.gd`, `ticker.gd` |
| 6. Evolution picks, tiers, affinities | `data/upgrades.json`, `upgrade_pool.gd` |
| 7. Scoring, game over, leaderboard | `scoring.gd`, `game_over.gd`, `leaderboard.gd` |
| 8. Meta-progression + unlock screen | `save_system.gd`, `meta_screen.gd` |
| 9. Headless balance sim | `tests/headless_sim.gd` |

Saves live in `user://` (leaderboard + meta). In the editor that resolves to
something like
`%APPDATA%\Godot\app_userdata\Plague Inc-ish\`.
