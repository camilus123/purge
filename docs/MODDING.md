# Modding purge

Everything that defines the game lives in plain files you can edit with a text editor: gameplay
numbers in `data/`, and models, sounds and looks through `data/assets.json`. Files are read from
disk when the game starts (they sit next to `purge.exe` in a build), so nothing needs rebuilding.

- Press **F6** in a debug build (`tools\run.ps1`) to reload every data and asset file without restarting.
- Run **`tools\validate.ps1`** after editing. It checks every file against its schema and checks
  that every id you refer to exists. Errors name the file and the field, for example
  `data/levels/frontier/level_01.json: waves[3].enemy: unknown enemy id 'enemy.frontier.dartt'`.
  Debug builds run the same check at startup and show the error count on the HUD.

## Where things are

| File | What it holds | Schema |
|---|---|---|
| `data/tech/weapons.json`, `shields.json`, `reactors.json`, `armor.json` | Tech items | `data/schemas/<name>.schema.json` |
| `data/tech/ship.json` | The player hull: speed, acceleration, hitbox, muzzles, model id | `ship` |
| `data/tech/power_model.json` | Reactor power split numbers and the list of damage types | `power_model` |
| `data/economy.json` | Starting credits and starting loadout | `economy` |
| `data/enemies/patterns.json` | Reusable movement and attack patterns | `patterns` |
| `data/enemies/*.json` | Enemy definitions (any number of files) | `enemies` |
| `data/levels/<set>/set.json` | A level set: name, order, list of level files | `set` |
| `data/levels/<set>/<level>.json` | One level: background, scroll speed, wave timeline | `level` |
| `data/assets.json` | Asset manifest: asset id to file or placeholder | `assets` |

The schemas are ordinary JSON Schema files; most editors (VS Code included) can use them for
autocomplete and inline checking.

## The mods folder

`mods/` sits next to the game and is never overwritten by updates.

- **Data:** a file at `mods/data/<same path>` replaces the built-in file of that path entirely
  (for example `mods/data/tech/weapons.json`). A file with a new name under `mods/data/tech/` or
  `mods/data/enemies/` is loaded in addition, so a mod can add items without copying a whole file.
  A new folder `mods/data/levels/<set>/` adds a level set.
- **Assets:** `mods/assets.json` has the same shape as `data/assets.json`; its entries replace or
  add to the built-in ones id by id. File paths in the manifest are looked up in `mods/` first,
  then in the game folder.

A complete worked example is in `examples/example_mod/`: a weapon family, an enemy with its own
patterns, a level set and a music track, all from mod files. `tools\example_mod.ps1 -Install` copies
it into `mods/`, `-Remove` takes it out, and `-Check` installs it, validates, flies its stage with
the automatic pilot and removes it again.

A file under `mods/data/enemies/` may hold enemies (`items`), patterns (`movement`, `attack`) or
both. A new file under `mods/data/tech/` is checked by the category of the items in it.

Saves cope with mods coming and going: a campaign gains a new level set at its end the next time
it is loaded, and a set that no longer exists is dropped from the save.

## Coordinates and conventions

- Playfield: 90 units wide, 120 tall. `x` runs from -45 (left) to 45, `y` from -60 (top) to 60 (bottom).
- In 3D, gameplay `x` is world `X`, gameplay `y` is world `Z`, world `Y` points up at the camera.
- 1 unit is about 1 metre. Speeds are units per second, angles are degrees, times are seconds.
- Hitboxes are circles given in data (`radius`, `hitbox_radius`), never taken from a model.

## Recipes

### Add an enemy

Add an entry to any file in `data/enemies/` (or a new file there):

```json
{ "id": "enemy.frontier.wasp", "name": "Wasp", "faction": "frontier",
  "hp": 45, "resist": { "energy": 0.0, "kinetic": 0.1, "explosive": 0.0 },
  "collision_damage": 25, "speed": 40, "radius": 2.8, "credits": 30,
  "movement": "move.zigzag", "attacks": ["atk.aimed.burst3"],
  "model": "enemy.frontier.drone" }
```

`movement` and `attacks` name patterns from `patterns.json` (up to 4 attacks, each with its own
timer). `model` names an entry in `data/assets.json`; reuse an existing one or add a new one.

### Add or change a pattern

Movement types: `straight`, `sine` (amplitude, frequency), `zigzag` (width, period),
`swoop_hold` (hold_y, hold_time, drift), `dive` (delay, dive_speed), `circle` (center_y, radius,
angular_speed, time), `path` (points as `[x offset from spawn, y]`).

Attack types: `aimed` (fan of `count` over `spread_deg`, centred on the player), `ring` (`count`
bullets all round; `rotate_deg` turns it into a spiral), `fan_down`, and `spawn` (launches `count`
enemies of type `spawn`, optionally with `spawn_movement`). Any shooting attack can fire in volleys
with `burst` and `burst_interval`; `bullet_lifetime` makes slow bullets linger (mines), and `persist` turns a
bullet into a hazard that stays and hurts for as long as the ship touches it (acid pools, fire).
`homing` (radians per second) makes bullets steer towards the ship; give them a `bullet_lifetime` so they burn out.
Weapons can set `armor_pierce` (0 to 1): the share of an enemy's resistance the hit ignores (beams and rails only).
`bullet_visual` names a sprite in the manifest.

### Special enemy features

| Field | Effect |
|---|---|
| `drops` | list of `{ "type": "credits" / "repair" / "shield" / "ammo", "value": n, "chance": 0..1 }` |
| `aura` | `{ "radius": r, "damage_mult": m, "attack_rate_mult": k }`: other enemies within `r` take `m` times the damage and attack `k` times as fast |
| `hitboxes` | list of `[x offset, y offset, radius]` circles for large or wide enemies; without it the single `radius` is used |
| `regen`, `regen_delay` | hit points regained per second, and the quiet time needed before it starts |
| `death_spawn` | `{ "enemy": id, "count": n }`: released where it dies (pods) |
| `stays` | never leaves the screen by itself (bosses) |
| `parts` | list of `{ "enemy": id, "x": dx, "y": dy }`: enemies that ride along and die with it |
| `protected_mult` | damage multiplier on the enemy itself while any part is alive |
| `phases` | list of `{ "hp_below": 0..1, "attacks": [...], "movement": id }`, entered as health drops |

A boss is just an enemy using these. Mark its wave with `"boss": true` in the level so the health bar
and the boss music appear, and set `boss_par_time` in the level for the time bonus.

### Add a level or a level set

A level is a timeline of waves. Each wave spawns `count` enemies, the first at time `t` and x
position `x`, each next one `dt` seconds later and `dx` units further along. A wave may override
the enemy's movement.

```json
{ "name": "Harbour Run", "scroll_speed": 12,
  "background": { "type": "terrain", "theme": "frontier" },
  "scroll_changes": [ { "t": 40, "speed": 18 } ],
  "waves": [
    { "t": 3, "enemy": "enemy.frontier.drone", "count": 6, "x": -25, "dx": 10, "dt": 0.2 },
    { "t": 9, "enemy": "enemy.frontier.dart", "count": 4, "x": 20, "dt": 0.4, "movement": "move.sine.wide" } ] }
```

Add the file name to `levels` in the set's `set.json`. For a new set, make a folder under
`data/levels/` with its own `set.json` (`id`, `name`, `order`, `levels`); it is picked up
automatically and ordered by `order`. The stage ends when every wave has been destroyed or has
left. `"loop": true` with `loop_length` makes an endless level like endless mode's
(`data/levels/sandbox`); `hp_scale_per_loop`, `damage_scale_per_loop` and `speed_scale_per_loop` make each round harder.
`"exit": "climb"` makes the ship pitch up and accelerate away once the stage is cleared (for a
stage that is followed by one in orbit).
`"walls": [{"t": 20, "half_width": 30}, ...]` narrows the way to that half width at that time,
moving smoothly between the marks (12 to 48: the playfield is 45 either side, and 48 is no wall
at all). The walls push the ship in without hurting it, and shots end at them. Finish with 48 to
let them open again.
Start any level directly with `tools\run.ps1 --level=frontier/1`, or step through all of them with
PgUp and PgDn.

### Add a weapon, shield, reactor, armor or special

Copy an entry in the matching `data/tech/` file (`weapons.json`, `shields.json`, `reactors.json`,
`armor.json`, `specials.json`) and give it a new `id`. Every item has `name`, `description`,
`category`, `branch`, `tier`, `cost`, and optionally `requires` (ids that must be owned first) and
`excludes` (ids that cannot be owned together with it; one side is enough). The shop draws a column
per branch, in the order branches first appear in the file, and a row per tier. The validator
rejects unknown ids, prerequisite cycles and items that could never be bought.

Weapons are built from components, so new weapons need no code:

| Field | Meaning |
|---|---|
| `behaviour` | `projectile` (default), `beam` (continuous; `damage` and `energy_per_shot` are per second) or `rail` (hold to charge, instant line) |
| `projectiles`, `spread_deg`, `spacing`, `random_spread_deg` | shots per trigger pull, fanned over `spread_deg` or side by side `spacing` apart |
| `pierce` | enemies a shot or beam passes through |
| `splash` | explosion radius on impact (damages everything in it) |
| `sweep_deg`, `sweep_speed`, `range`, `beam_width` | beams: side-to-side sweep, reach and thickness |
| `charge_time`, `charge_exponent` | rails: seconds to full charge; fired on release, power = charge fraction ^ exponent (2.41: 75% charge = 50% power) |
| `heat_per_shot`, `heat_capacity`, `heat_dissipation`, `spin_up` | kinetic drawbacks |
| `power_scaling` | `[multiplier at 0% weapon power, at 100%]` for `damage` and `fire_rate` |

Specials: `ammo` (uses), `restock_cost` (per use), `volley`, `spread_deg`, `launch` (`forward` or
`behind`), `cooldown`, `effect: "shockwave"` with `shockwave_damage`, or a `projectile` with `speed`,
`damage`, `splash`, `homing` (turn rate), `wander`, `fuse`, `proximity`, `drift` and an optional
`burst` (bomblets: `count`, `speed`, `damage`, `splash`, `lifetime`).

Try any item without buying it: `tools\run.ps1 --level=frontier/1 --loadout=weapon.phaser.t3,special.mines.t2`.

### Economy and difficulty

`data/economy.json` holds starting credits and loadout, the sell refund, the repair price and the
weights of every line on the results screen. `data/difficulty.json` lists the difficulty levels; add
one and it appears in the new-game menu.

### Replace a model

1. Export the model as glTF binary (`.glb`) and put it in `assets/models/` (or `mods/assets/models/`).
2. Point the asset id at it in `data/assets.json` (or `mods/assets.json`):
   `"enemy.frontier.drone": { "file": "assets/models/drone.glb", "scale": 1.0 }`

Model conventions: Y up; player ships face **-Z** (up the screen), enemies face **+Z** (down the
screen); the pivot is the centre of the ship at deck height; size the model in metres (the player
ship is about 7 wide) or use `scale`. Emissive materials glow. Named empty nodes for engines
(`engine_*`), muzzles (`muzzle_*`) and weak points (`weak_*`) are reserved for later milestones.
Textures: PNG or KTX2 embedded in the `.glb`, 1024 or 2048 square is plenty. If the file is
missing or broken the game logs a warning and shows the entry's `placeholder` shape if it names
one, otherwise a magenta box, instead of crashing.

Add `"surface"` to give the model the game's own hull surface in place of its plain materials:
`"player"` (clean panels), `"plated"` (Frontier armour), `"tissue"` (the Bloom) or `"forged"`
(Pyre iron). The surface keeps each material's colour, metal and roughness; materials that glow
are left alone. `"panel"` sets the size of the panels in metres (0 picks the usual size).

The game's own models are not drawn by hand: each is a short function in
`tools/models/build.py` that puts parts together with the helpers in `tools/models/shipkit.py`
(a body through cross-sections, flat plates, tubes, turned shapes, bending limbs, balls and
blocks). With Blender installed, `.	ools\models.ps1 drone carapace` builds those two and
`.	ools\models.ps1` builds all of them into `assets/models/`. To see the result without
starting a stage: `.	ools\model_sheet.ps1 -Out sheet.png -Ids enemy.frontier.drone,enemy.bloom.carapace`.
A boss model must keep its mounts where `data/enemies/*.json` puts the boss's `parts`.

### Change how bullets and effects look

Sprites in the manifest are drawn procedurally: `color` (RGB 0 to 1), `intensity` (above 1 glows),
`width`, `length` and `core` (size of the white centre, 0 to 1). Enemy bullets always get a dark
rim so they stay readable. `mode` picks how an effect sprite is drawn: `glow` (default), `puff`
(a ball of fire that swells and breaks up), `ring` (an expanding shock ring) or `smoke`. Explosions
are built from `fx.flash`, `fx.ring`, `fx.fire`, `fx.smoke` and `fx.spark`; change their colours and
sizes there. A `.glb` model keeps its own materials unless its entry sets `"surface"` (see
"Replace a model").

### Replace a sound or the music

`"sfx.weapon.laser": { "file": "assets/audio/laser.ogg", "volume": 0.5 }`. OGG Vorbis or WAV.
An entry can also list several takes, `"files": ["a_1.wav", "a_2.wav"]`, one of which is picked
at random each time, and `"loop": true` for a sound that is held (beams, the railgun charge).
`"synth"` names the built-in placeholder that plays if the file is missing. The shipped
effects are made in code by `toolsender_sfx.ps1`; to measure a mix, run the game with
`--record-audio=out.wav` and it writes everything it played. Music works the same way: `music.menu`, `music.shop`,
`music.stage.frontier` and `music.boss` point at looping `.wav` or `.ogg` files, and a level picks its track with `"music"`.

To use your own music, put the files in `mods/audio/` and add to `mods/assets.json`:

```json
{ "sounds": { "music.stage.frontier": { "file": "audio/my_track.ogg", "volume": 0.8 },
              "music.boss": { "file": "audio/my_boss_track.ogg" } } }
```

The music ids are `music.menu`, `music.shop`, `music.boss`, `music.stage.frontier`,
`music.stage.bloom` and `music.stage.pyre`. Tracks loop from end to start, so cut them to loop. An entry's `"classic": { "synth" or "file", "volume" }` is what plays when the player picks
Classic in the settings; a sound or track a mod puts in plays in both styles. Give each track a `volume` so it is as loud
as the others: the shipped ones are set to play at -18 LUFS (a track measured at -12 LUFS gets 0.5).

### Put a photograph on the planet

Orbit backgrounds can wrap a world map round the planet. The image must be equirectangular: the
whole globe unwrapped into a rectangle twice as wide as it is high, north at the top (NASA's Blue
Marble maps are in this form). JPEG, PNG or WebP; 4096x2048 or 5400x2700 is plenty.

1. Put the file in `assets/textures/` (or `mods/textures/`).
2. Name it in the manifest: `"textures": { "tex.planet.surface": { "file": "assets/textures/earth.jpg" } }`
3. Use it in a level: `"background": { "type": "orbit", "theme": "asteroids", "planet_texture": "tex.planet.surface" }`

Optional keys in the background: `planet_clouds` (a greyscale cloud map, drifts slowly),
`planet_night` (city lights, shown on the dark side), `planet_latitude` (which latitude passes
under the ship, default 25), `planet_longitude` (where the flight starts, in degrees) and
`planet_brightness`. `planet_cloud_threshold` (default 0.35) treats cloud-map values below it as clear sky. If a file is missing the planet is painted by the shader instead.

### Ground textures

The ground shader takes detail from nine tiled photos named `tex.ground.grass`, `soil`, `forest`,
`sand`, `concrete`, `asphalt`, `rock`, `crust` and `lava` in the manifest's `textures`, and
asteroids use `tex.rock`. Only the pattern of each photo is used (its colour relative to its own
average), so replacing one changes the grain of the ground, not the colours of a stage; those are
the theme's. Any square, seamless image works. If any of the nine is missing the ground is painted
by the shader as before.

### Give a stage a designed map

By default the ground is made by rules and never ends. A stage can instead fly over a map that was
laid out as a whole. Add `"map": "level_01_map"` to the level's `background`; the game then reads
two images beside the level file, `level_01_map_ground.png` and `level_01_map_roads.png`, and the
numbers `width`, `length` and `y_top` from `level_01_map.json`.

You do not paint those images. You write the layout file and bake it:

```
python tools\make_map.py data\levelsrontier\level_01_map.json
```

The layout file lists the `sea` (polygons), `rivers` (a line of points with a half width at each),
`towns` (a centre, a radius across and along, and how much of it is the built-up centre) and
`roads` (each a `type` of `highway`, `street` or `lane` and a line of points). A road
can also be of type `rail`, and any road with `"bridge": true` is drawn above the others (it
goes into a third image, `<level>_map_over.png`). For a stage flown at dusk,
`python tools/make_lamps.py <level>_map.json` adds `<level>_map_lamps.png`, the street lamps along
those roads. Streets round town
blocks are added for you. `x` runs from -72 to 72; `y` starts at `y_top` (just behind the start of
the stage) and decreases as the ship flies on, about 25 to 35 units a second. `woods` and `farms`
set how much of the rest is covered and how big the patches are. The tool needs Python with numpy,
scipy and Pillow. `python tools\make_map.py --design frontier1` rewrites the built-in layout from
its recipe in the tool and bakes it.

A fourth image, `<level>_map_relief.png`, is optional: the slope of the real ground (red across,
green along, 0.5 = level) and its height in blue. `tools\osm_to_map.py` makes it from SRTM data.

Two more optional images add variety. `<level>_map_cover.png` holds four more kinds of ground in
the same encoding as the ground image (red meadow, green orchard, blue bare ground or quarry, alpha
paved yard or car park); `tools\make_map.py` bakes it from `meadows`, `orchards`, `bare` and
`paved` outlines in the layout. `<level>_map_colour.png` is a tint: each channel is half of the
factor the ground colour is multiplied by (0.5 = unchanged). `tools\osm_to_map.py` makes it from
a satellite picture. Leave either out and the stage looks as it did without it.

The alien growth can be placed on a map as well: `<level>_map_growth.png` (red = sites as a
distance to their edge, 0.5 at the edge and 1/32 per unit; green = tendrils likewise at 1/8 per
unit; blue = how sick the land round them is) and `<level>_map_growth.json` with `"level"`,
`"sites"` (x, y, radius each) and `"tendrils"` (x, y, half width, repeated along each one). With
them the game raises the sites into mounds, builds the tendrils and pods in 3D and leaves out the
scattered creep it would otherwise paint.

Real buildings are optional too. `<level>_map_buildings.json` holds `"buildings"`, a list in which
each building is a row of numbers: 1 for a flat roof or 0 for a pitched one, its height, the
direction of its ridge (radians), the centre x and y, half its short side, then its corners
(x, y, x, y, ...) in order, anticlockwise, in map units. When the file is there the game builds
them and leaves out its stand-in boxes. `<level>_map_roofs.png` (grey, same size as the ground
image, white where a building stands) keeps trees off them. `tools\osm_to_map.py` writes both.

If the files are missing the stage falls back to the rule-made ground.

**From a real place.** `python tools\osm_to_map.py frontier1` builds a layout from OpenStreetMap.
A recipe at the top of that tool names a motorway, a start point, a rough heading and the scale
(7 metres to a unit). The tool follows the motorway for the length of the stage, smooths that path
into the strip's centre line and unrolls everything within about 750 m of it. In such a layout,
`built` holds outlines of built-up areas, and `woods_areas` and `farm_areas` hold outlines of woods
and fields, in place of the generated ones. Downloads are kept in `build\osm_cache`. Anything made
this way must credit OpenStreetMap and stays under the Open Database License.

### Colour palettes

`palettes` in the manifest lists alternative looks the player can pick under Options,
Accessibility. A palette overrides parts of sprites by id:

```json
{ "palettes": { "colorblind": { "sprites": { "proj.enemy.orb": { "color": [1.0, 0.6, 0.1] } } } } }
```

The built-in `colorblind` palette makes the player's shots blue or white, enemy shots orange or
yellow, and ground hazards red. Give a new enemy bullet sprite an entry there too, and run
`python tools/palette_check.py` to see that the groups still stay apart.

### Balance numbers

`tools\balance.ps1` prints (and writes to `build\balance.md`) every weapon's damage per second at
50% and 100% weapon power, what its reactor can sustain, damage per credit, each stage's enemy
health against each damage type, and what a perfect run pays next to what each tier costs. It
reads the data files, mods included, so run it after changing numbers.

`toolsalance_sim.ps1` goes further: an automatic pilot flies the whole campaign with nothing
drawn (about 90 seconds) and prints, per stage, the kills, damage taken, boss time and credits.
`--plan=weapon1,weapon2,shield,armor,reactor,special` picks the families it buys,
`--tier=0` skips the shop and gives it gear that grows with the stage, `--difficulty=hard` and
`--stages=12,13` narrow it down. Use it to compare equipment after changing numbers; its damage
taken says little about how hard a stage is for a person.

## Licensing

List every third-party file in `assets/CREDITS.md` with its source and license before committing it.
