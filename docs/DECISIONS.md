# Decisions

Questions, answers and decisions, newest section last. Dates are ISO (YYYY-MM-DD).

## 2026-11-26: Owner decisions given in the brief

| Topic | Decision |
|---|---|
| Name | **purge** (game and GitHub repository) |
| Engine | Godot 4, the copy in `H:\temp\godot` |
| Look | 3D models on a fixed, slightly tilted top-down camera, gameplay on a 2D plane |
| Playfield | Centered vertical playfield, HUD in side panels |
| On death | Restart the stage, keep all upgrades; credits from the failed attempt are lost |

## 2026-11-26: Section 0 questions and answers

| # | Question | Owner's answer |
|---|---|---|
| 1 | How is the GitHub repo created? | Owner created it: `https://github.com/camilus123/purge` |
| 2 | Visibility and license? | Set by the owner on GitHub. The repo ships a **GPL-3.0** `LICENSE`, so the project is GPL-3.0 |
| 3 | Difficulty levels? | Easy / Normal / Hard, chosen at the start of a run |
| 4 | Placeholder art sources? | Everything generated in code first (procedural meshes, shaders, synthesized sounds). Later only CC0 packs, each logged in `assets/CREDITS.md` |
| 5 | Music? | Procedurally generated placeholder tracks until real music is supplied |
| 6 | Unlocking? | Completing a set unlocks the next for single-set play; an "unlock everything" switch lives in data |
| 7 | Language? | English only; UI text kept in a strings file so it can be translated later |
| 8 | Gamepad? | Not now; the input layer is designed so it can be added |
| 9 | Check-ins? | Report at the end of each milestone; stop after Milestone 2 for feedback on control feel |
| 10 | Testing on the owner's PC? | After Milestone 2 the owner gets a one-line launch command or a build |

## 2026-11-26: Technical decisions (Milestone 1 and 2)

- **Engine version pinned: Godot 4.7.2 stable, standard build** (`4.7.2.stable.official.ed1daf0bf`).
  It is not the .NET build, so there is no C#. Gameplay is GDScript; GDExtension is the fallback
  if profiling ever shows GDScript is too slow for the bullet manager. Export templates for 4.7.2
  are already in `H:\temp\godot`.
- **Renderer:** Forward+.
- **Fixed timestep:** gameplay simulation runs at a fixed **240 ticks per second** in
  `_physics_process`; rendering interpolates between the last two ticks. Behaviour is identical
  at any display framerate. 240 was chosen over 120 to keep mouse-to-ship latency at one 4 ms tick.
- **No engine physics for gameplay.** Bullets, enemies and collisions are a custom simulation on
  flat arrays (circle hitboxes from data, column broadphase). Bullets are drawn with one
  MultiMesh per side, updated with a single buffer upload per frame.
- **Simulation is separate from presentation.** `game/scripts/sim/` has no node or rendering
  dependencies and receives its data as dictionaries, so tests can run it headless.
- **Playfield:** 90 x 120 gameplay units. The 3D world renders into a SubViewport with a fixed
  aspect ratio of about 4:5 (derived from the camera: 30 degree vertical FOV, 10 degree tilt), shown
  centered; side panels take the rest. On 3440x1440 the playfield is about 1150x1440 pixels.
- **Data and assets are loaded loose from disk at runtime**, from `data/` and `assets/` beside the
  project (in the editor) or beside the executable (in a release build). They are not baked into the
  Godot pack. This is what makes editing and the `mods/` override folder work without a rebuild.
- **Data format:** JSON as the brief asks. Tech files are `{ "items": [ { "id": ... } ] }`.
  Schemas and the validator arrive in Milestone 3.
- **UI scaling:** `canvas_items` stretch with `expand` aspect on a 1080-high base, so the HUD scales
  with screen height and the side panels absorb any extra width.
- **Git identity:** commits use the owner's GitHub no-reply address.
- **Power model (starting formulas, all numbers in `data/tech/power_model.json`):**
  - weapon share `w = 1 - shield share`; weapon pool refills at `reactor.output * w` per second, capped by the capacitor;
  - shield recharge = `shield.recharge * shield_share * shield_recharge_share_scale * (reactor.output / reference_reactor_output)`,
    so the table values in the brief apply at a 50/50 split with the reference reactor;
  - each weapon lists `power_scaling` ranges (value at 0% and at 100% weapon share) for damage and fire rate;
  - an empty pool multiplies fire rate by `starved_fire_rate_mult` instead of stopping the weapon.
- **Mirror shield maths:** `bleed` share of incoming damage goes straight to the hull, the rest hits the
  shield; `reflect` share of what the shield absorbed is dealt to the attacker (nearest enemy if gone).

## 2026-11-26: Renderer backend test (Vulkan vs Direct3D 12)

Measured with the release build (`build\purge.exe -- --bench=8`) at 3440x1440 borderless on the
target PC (Ryzen 9 5950X, Radeon RX 9070), uncapped, MSAA 2x, glow on. The stress scene keeps 60
enemies alive, all firing rings, with about 500 bullets on screen.

| Scene | Driver | Average fps | 1% low fps | 99th percentile frame |
|---|---|---|---|---|
| Stress | Vulkan | 379 to 432 | 168 to 171 | 5.8 to 5.9 ms |
| Stress | Direct3D 12 | 463 to 491 | 183 to 199 | 5.0 to 5.5 ms |
| Normal play | Vulkan | 670 | 265 | 3.8 ms |
| Normal play | Direct3D 12 | 784 | 306 | 3.3 ms |

**Decision: Direct3D 12 is the default driver on Windows** (`rendering_device/driver.windows`).
Vulkan remains available with `--rendering-driver vulkan`.

Open performance item: normal play is far above 240 fps, but in the stress scene about 2 to 6% of
frames still take longer than 4.6 ms, so the "stable 240 in the heaviest scene" target is not met
yet. GPU time is under 0.5 ms and game scripts average 0.7 ms per frame, so the long frames come
from the engine's render/present step, not from gameplay code. To be profiled further (frame pacing
with a 240 cap, tick/frame alignment) before bosses arrive in Milestone 5.

## 2026-11-26: Other Milestone 2 decisions

- The HUD is built from retained nodes that only change when a value changes; drawing text every
  frame in script cost over 2 ms on redraw frames.
- Bullets upload only position and velocity; the shader orients and stretches the sprite and steps
  it back along its velocity for render interpolation.
- Tests live in `game/tests/` (they must be inside the Godot project to run); `tools/test.ps1` runs them.
- Command-line switches (`--windowed`, `--set=key=value`, `--bench`) never write to the saved settings.

## 2026-11-26: Owner feedback after Milestone 2

- Controls and the build "work good"; go-ahead to continue past Milestone 2.
- **Stage look (design change):** at least some stages fly low over the planet surface, close enough
  to see the ground. Set 1: buildings, roads, grasslands. Set 2: the same kind of world visibly
  infested (buildings, roads, forests overgrown by the swarm). Set 3: like the normal world but red,
  cracked and with flowing lava. Orbital backgrounds remain an option for other stages.
- Implemented as a level background type: `"background": { "type": "terrain" | "orbit", ... }` in the
  level file. The terrain type is a procedural ground shader plus streamed 3D buildings; a
  `corruption` value is reserved for the infested and burning variants.
- Bug fixed: the mouse cursor stayed visible at startup until the pause menu was opened and closed.
  The capture is now re-applied during the first frames and when the window regains focus.
- **Performance finding:** with the terrain background the release build runs the stress scene
  (60 enemies, about 500 bullets, 3440x1440, Direct3D 12) at about 1300 fps average with a 1% low of
  about 745 fps and no frame over 4.6 ms. The long frames seen in Milestone 2 therefore came from the
  orbital background (procedural planet and starfield shaders), not from gameplay. The orbital
  background must be made cheaper (for example by baking the planet to a texture) before it is used
  in a real stage.

## 2026-11-26: Milestone 3 decisions (data systems)

- **Schemas** are JSON Schema (draft-07 subset) in `data/schemas/`. The validator supports `type`,
  `properties`, `required`, `additionalProperties`, `items`, `enum`, `minimum`, `maximum`, `minItems`,
  `maxItems`, plus one custom keyword, `x-ref`, which says a string must be a known id of a kind
  (tech, enemy, movement, attack, damage_type, model, sprite, sound, shield_visual). Unknown fields
  are errors, so typos are caught.
- **Mods override whole data files** by relative path, and extra files in `mods/data/tech` or
  `mods/data/enemies` are merged in. Per-field patching was rejected as harder to reason about.
  Asset manifest entries are overridden one id at a time.
- **Patterns are separate objects referenced by id**; an enemy has one movement pattern and up to
  four attack patterns, and a level wave may override the movement.
- **A stage ends** when all waves have spawned and no enemy is left. Until the results screen and
  shop exist (Milestone 4) the game rolls on to the next level of the set after 3.5 seconds.
- **Models load at runtime** from `.glb` through the asset manifest; sounds from `.ogg` or `.wav`.
  Built-in looks are named placeholders in the same manifest, so real art replaces them one id at a time.
- The validator runs at startup in debug builds only; release builds skip it to keep loading fast.
- Hot reload (F6) is available in debug builds only and restarts the current level.

## 2026-11-26: Startup cursor ring

- Symptom (owner's PC): a blue ring stayed at the screen centre from launch until the pause menu
  was opened and closed. It is the Windows launch-feedback cursor. Godot polls messages instead of
  blocking on them, so Windows never ends that feedback early, and because a captured pointer never
  moves, nothing refreshes the stale image. Hiding an already hidden pointer is a no-op.
- Fix: during play the pointer image is transparent, and once a second the mouse mode is switched to
  visible and back to captured in the same frame, which forces a real pointer change.

## 2026-11-26: Start menu instead of cursor workarounds (owner's suggestion)

- Four timed attempts to hide the Windows launch ring from code all failed on the owner's PC; hiding
  only worked when it followed a real key press or click (the pause menu). The timed workarounds
  were removed.
- The game now opens on a start menu (the pause menu with a Start button), so play always begins from
  a click or key press. Benchmark and demo runs skip it. This menu grows into the main menu in Milestone 4.

## 2026-11-26: Milestone 4 decisions (shop and tech tree)

- **Tech tree size:** 80 items. Shields: Bulwark, Flicker, Mirror (5 tiers each). Weapons: Pulse Laser
  (bolts, twin bolts, then a beam), Scatter Emitter (particle fan), Arc Phaser (sweeping piercing beam),
  Coil Rail (charged instant line), Chain Gun, Flak Cannon (explosive splash), 5 tiers each.
  Specials: Seeker Pod, Hornet Swarm, Breaker Torpedo, Cluster Bomb, Shockwave Bomb, Mine Layer
  (3 tiers each). Reactors: Fission Cell I-II, then Steady (Lattice) or Surge (Surge Bank) for tiers
  3-5. Armor: Standard, then Heavy or Reactive for tiers 2-5. Steady/Surge and Heavy/Reactive were
  mutually exclusive (`excludes`, which works in both directions) until 2026-12-02; see below.
- **Start of a run:** 3,000 credits (x difficulty), owning Fission Cell I, Standard Plating and Pulse
  Laser I. No shield, no second weapon and no special: the first shop visit is a real choice.
- **Ammo counts uses.** A Seeker Pod use fires a volley of 3-5 missiles; buying a special fills it.
- **Selling:** blocked for items another owned item is built on, and for the equipped reactor or
  armor (the ship needs one of each). Buying the next tier of the equipped branch equips it.
- **Hull damage carries between stages** and is repaired in the shop (3 credits per point, partial
  repairs allowed). A death restarts the stage with the armor and ammo the stage began with.
- **Stage results** use `economy.json` "results": kill credits, kill-percentage tiers, accuracy
  (scaled above 20%), hull bonus (full bonus with no hull damage), boss kill and boss time bonus
  (levels mark boss waves with `"boss": true` and set `boss_par_time`), then the difficulty multiplier.
  Pickups and secrets have their lines ready but arrive with the level content in Milestone 5.
- **Accuracy** counts each primary-weapon projectile once (pierce hits do not inflate it); beams count
  one shot per 0.1 s of firing; specials are not counted.
- **Saves:** three slots, JSON in the user folder, version 1, saved when entering the shop and when
  launching a stage. Quitting mid-stage resumes at the shop before that stage. Loading a save starts
  a new shop visit, so same-visit full refunds do not survive a reload.
- **Unlocks:** completing a set is remembered in `user://profile.json`; single-set play offers a set once
  the one before it is completed, all sets in debug builds or when `unlock_all_sets` is true.
- **Every way into play still starts from a click** (Launch in the shop), keeping the cursor fix.
- **Quick play** (`--level`, endless mode, benchmarks) skips the shop and saving.

## 2026-11-28: Owner feedback and Milestone 5 decisions (Set 1 "Frontier")

- **Coil Rail (owner):** fires on release, not by itself. Early release fires at reduced power on a
  smooth curve where 75% charge gives 50% power (`charge_exponent` 2.41 per weapon in data).
- **Stuck test windows (owner report):** cause found. Launching the game right after adding a new
  script class, before the engine had indexed it, made the main script fail to load and left a
  window open doing nothing. `tools/run.ps1` and `tools/shot.ps1` now index first, and a
  dependency-free `Watchdog` autoload closes any automated run after a time limit.
  `tools/shot.ps1` takes screenshots in an off-screen window that never takes keyboard focus.
- **Stages:** Coastal Approach (low over the coast), Asteroid Belt (orbit, mine-layers), Shipyard
  (orbit, turrets, mini-boss Bastion Platform), Ocean Descent (low over open sea, carriers), Fleet
  Blockade (low over the capital at dusk, boss Dreadnought Halberd). Three of the five fly low over
  the surface, as the owner asked; two stay in orbit for variety.
- **Bosses are ordinary enemies built from data:** `stays` (never leaves), `parts` (other enemies
  that ride along at an offset), `protected_mult` (damage multiplier while any part lives) and
  `phases` (a health threshold that swaps the attack list and optionally the movement). The stage
  ends when the boss and everything else on screen is gone.
- **New reusable pieces:** attack type `spawn` (carriers launch other enemies), `aura` on an enemy
  (shield projector: enemies in range take a fraction of the damage), `bullet_lifetime` (mines),
  `drops` (pickups: credits, repair, shield, ammo, each with a chance).
- **Pickups** drift down the screen, are pulled in when the ship is near (`magnet_radius` in
  `ship.json`) and credit pickups add a line to the results screen.
- **Damage numbers** are grouped per enemy every quarter second so beams do not flood the screen;
  they can be turned off in the settings.
- **Music** is three placeholder loops composed in code by `tools/render_music.ps1` and stored as
  `.wav` files in `assets/audio` (my own work, listed in `assets/CREDITS.md`). They are files rather
  than something generated at startup so they can be replaced like any other asset; rendering all
  three takes a few seconds.
- **Orbit backdrop performance:** the planet shader was cut from 5 noise octaves to 3 and lost its
  city-light pass; asteroids and girders are instanced meshes kept well below the flight plane.

## 2026-11-28: Milestone 6 decisions (Set 2 "Bloom")

- **Owner feedback applied first:** chain gun heat fixed for every tier, pickups as symbol tiles,
  several hit circles per large enemy (`hitboxes`), bosses bank with their turrets riding the roll.
- **Names are our own:** Skitter, Flit, Bile Thrower, Carapace, Blister Pod, Sinew Wall, Chorus Node,
  Brood Mother (stage 3 mini-boss) and The Root Mind (stage 5 boss) with Root Eyes and Root Tendrils.
- **Weakness design:** most of the swarm takes +15% kinetic and +30% explosive damage and resists 25%
  of energy damage. The Carapace is the exception (armored against bullets and beams, weak to
  explosives). Sinew Walls regenerate 55 hp/s after one quiet second, so weak sustained fire cannot
  kill them; the Brood Mother and Root Mind regenerate too.
- **New reusable pieces in data:** `regen` / `regen_delay`, `death_spawn` (pods), `attack_rate_mult` on
  an aura (Chorus Node), `persist` on an attack (acid pools: a lingering bullet that damages every
  quarter second while touched and is cleared by the Shockwave Bomb), and `alpha` on a sprite.
- **Stages:** First Contact (healthy world, 12% creep), Spreading Rot (50%), Spore Storm (70%, spore
  clouds, Brood Mother), Living Hive (all tissue), Heart of the Swarm (95%, Root Mind). All five fly
  low over the surface. Buildings, roads and fields are the same procedural world as Set 1 with the
  creep growing over it, as the owner described.
- **Balance is untested by a person.** The self-playing test clears every stage with top-tier flak
  and chain gun; enemy health is roughly double Set 1 on the assumption that the player arrives
  with about 25,000 credits of equipment. Single-set play starts with 26,000 credits.

## 2026-11-28: Saves and replay (owner request)

- A finished run used to be marked finished and hidden from Continue and Load. Now it stays a normal
  save: after the end screen the game returns to the run's shop.
- The shop has a stage picker listing every stage the run has reached. Earlier stages can be
  replayed with the current ship; replays pay credits like any stage (the owner asked for replay
  with the equipment owned at the end; if farming credits this way makes the game too easy, a
  reduced replay payout is a one-number change in the economy).
- `RunState` is now save version 2 with `furthest` (the highest stage open to the run). Version 1
  saves load fine: `furthest` is worked out from their position, and a finished version 1 save
  opens with every stage available.
- An owned weapon may be equipped in both weapon slots (owner request); it is still one purchase.

## 2026-11-28: Save on every change; turrets are on top of the hull (owner feedback)

- Saves used to happen only when the shop opened, on Launch and on "Save and quit". Closing the game
  on the results screen lost the cleared stage, and closing it in the shop lost purchases. Now
  every shop action saves, clearing a stage banks and saves before the results are shown (the run
  already stands at the next stage), and every quit route saves. Quitting in the middle of a stage
  still returns to the shop before that stage, with everything owned at that point.
- Rear turrets could only be hit by the railgun because other shots stopped on the hull circles in
  front of them. Rule added: a shot touching a hull that still has parts keeps going if its path
  leads to one of those parts; a beam that crosses a part ignores the hull of that part's owner.

## 2026-11-28: Milestone 7 decisions (Set 3 "Pyre")
- Pyre's identity is armor: heavy units resist 60% of kinetic and explosive damage and take 10% extra
  energy damage. This makes the weapon choice in the shop matter for the first time. So that kinetic
  builds are not locked out, the Coil Rail ignores 75% of resistance (`armor_pierce`).
- Pyre bullets are violet and homing shots cyan, on purpose: orange shots would vanish against lava.
- Homing enemy shots turn slowly (about 1.5 rad/s) and burn out after 5 seconds, so they can be
  out-flown or led into a wall of the playfield; they are not shot down.
- Backdrops reuse the planet-surface shader: scorched ground, lava in the river bed, dark cracked
  rock with glowing veins where Bloom has creep. "Through the Rift" reuses the hive tunnel mode.
- The terrain noise hash was replaced by one that stays exact far from the origin. Set 1 and 2
  terrain keeps its character but the exact noise pattern differs from before.
- Balance of Pyre is untested by a person; the automated pilot clears it only with top-tier gear.

## 2026-11-29: Milestone 8 decisions (polish and performance)
- Rebinding stores one key or mouse button per action in the settings file. Esc is always added to
  Pause so the menu cannot be locked away. Binding a button another action uses swaps the two
  instead of leaving one action unbound. Debug keys (F3 to F6, PgUp, PgDn) are not rebindable.
- "Invert wheel" became "Swap the two power-shift bindings": it works whatever the two are bound to.
- Quality presets set anti-aliasing, glow, render scale, buildings and clouds, and spark density;
  touching any of those by hand shows the preset as Custom. Gameplay never depends on them.
- The colour-blind palette is data (`palettes` in the asset manifest), so mods can add palettes
  and must be able to cover their own sprites. Blue against orange was chosen because that pair
  stays apart for red-green colour blindness, the common kind. Not checked by a colour-blind person.
- Background brightness is a separate accessibility slider: it darkens planet surfaces only.
- The balance tool reads data and does arithmetic; it does not simulate play. It reports health,
  pay and prices, and says plainly that it cannot judge bullet patterns.
- Balance change from its first run: the beam lasers (tiers 4 and 5 of the laser family) sustained
  less damage than the Twin Pulse Laser below them at twice the price. Raised 50% and 40%.
  Left alone and worth watching: the Phaser family has the lowest numbers by far (it sweeps and
  hits many targets, which the report cannot count), and a perfect campaign pays about 157,000
  credits, which buys nearly everything.
- The modding proof is an example mod kept outside `mods/` so it is not active by default.
  `tools\example_mod.ps1 -Check` is the proof that it works with no code: it validates with the
  mod installed and flies the mod's stage with the mod's weapon, enemy and music.
- Performance at 3440x1440 (Radeon RX 9070, Direct3D 12, measured with the window off-screen):
  stress scene 819 fps average, 1% low 420 fps; real stages about 1,200 fps. No optimisation was
  needed in this milestone. The Low preset barely changes the frame rate on this machine because
  the game is limited by script time there, not by the graphics card; it exists for weaker cards.

## 2026-11-29: Visual pass 1 (owner chose "step 1" of the art plan)
- Plan agreed with the owner: (1) a lighting and material pass in code, (2) real models for one set
  as a trial (CC0 packs, licenses checked first, ask before downloading), (3) decide what to do
  about Bloom, Pyre and the bosses, which free packs do not cover.
- Surface detail is a shader on the placeholder models (`hull.gdshader`), projected from model
  space, so every existing and future placeholder gets it with no UVs or textures. The style
  (plated, tissue, forged) follows the faction prefix of the placeholder name.
- Panel size is per model class: small plates on a capital ship read as brickwork (first try),
  so bosses and other large hulls use plates about twice as big.
- The ground is drawn unlit, so shadow maps cannot fall on it. Ships cast real shadows on
  themselves and each other; on the ground they get soft dark patches at a fixed offset.
- Smoke is the only effect that is not additive; it has its own shader and draw call so it can
  darken what is behind it.
- Cost, measured at the owner's settings (3440x1440, 8x anti-aliasing, 150% render scale) in the
  stress scene: 395 fps average, 1% low 267 fps with shadows; 510 and 319 without.
- Not done in this pass: buildings are still plain boxes, the ground is still painted by a
  shader, and the fire and acid hazards on the ground are flat discs.

## 2026-11-29: Ground, buildings and asteroids (owner request)
- Ground photos supply detail only: each is divided by its own average colour and multiplies the
  stage's palette. The palette was tuned so shots stay readable, and themes recolour the same
  ground for Bloom and Pyre, so the photos must not bring their own brightness or hue.
- 2K textures are enough: at 3440x1440 with 150% render scale the ground shows about 16 pixels per
  unit and a 2K tile over 34 units gives 60 texels per unit. 4K would not be visible (the owner
  allowed higher resolutions "where it would improve things").
- Only the colour maps are used. The ground is unlit, so normal and roughness maps would do nothing.
- Buildings stay boxes drawn through one MultiMesh (two boxes per plot so towers can step in);
  all the detail is in `building.gdshader`, worked out from each box's size.
- Asteroids are generated: a 48x28 sphere displaced by noise with craters, five variants.
- Cost at the owner's settings in the stress scene: 394 fps average with ground textures, 403
  without; real stages 450 to 470 fps. Buildings and asteroids made no measurable difference.

## 2026-11-29: Shipyard, islands, ocean, clouds (owner feedback on stages 3 and 4)
- Rendering was already physically based with ambient occlusion (tied to the Shadows option);
  what was missing was relief. `hull.gdshader` now tilts the normal by the screen-space slope of
  a height it already computes (plate edges, wear, veins), so no normal maps or tangents are needed.
- Shipyard structures are generated meshes using the same plated material as the ships, in darker
  steel so they stay behind the action; 26 structures instead of 80 beams.
- Open-sea stages switch off farms, highways and the river in the shader (`mainland`); the height
  field that decides land and sea also drives the beach, the shallows and the surf.
- Clouds are one density function sampled three times (cloud, its shadow, and towards the sun for
  shading). Coverage was retuned: `cloud_cover` 0.45 is now roughly a sixth of the sky.
- Measured at the owner's settings: real stages 385 to 450 fps average with the slowest 1% of
  frames above 325; the stress scene 350 to 360 average with 1% lows near 232, lower than the 269
  measured earlier in the day. Runs varied with what else the machine was doing, so the cause is
  not pinned down. Shadows off gives 438 and 265.

## 2026-11-29: Ground relief (owner: "more detail for the ground")
- The ground stays an unlit shader, but it now gathers a height while it paints (`ht`) and shades
  itself from the slope of that height, measured in screen space and converted to ground space.
  No normal maps, and one shading step covers every kind of ground.
- Anything that feeds the relief must be smooth noise (`gnoise`, quintic gradient noise). Value
  noise has creases at its cell edges; shaded, they showed as blocky patches on the sea.
- Two attempts at sun sparkle on the open sea (wave-normal glints, then patches of fine sparkle)
  both read as white static at this scale and were removed. The sea is swell, faint ripples and a
  soft sheen. A photographed water texture is the next thing to try if it is still too plain.
- Building shadows are flat dark rectangles laid on the ground from the plot towards the side
  away from the sun, stretched by the building's height (a real projection would be sheared).
- Cost at the owner's settings: stage 4 (sea, clouds) about 330 fps average with 1% lows of 290;
  other stages 375 to 385 with lows above 320; the stress scene 370 with lows of 258.

## 2026-11-29: Ocean, city edges, shimmer, boss deaths (owner feedback)
- Ocean: flight simulators tile wave normal maps at several sizes moving in different directions,
  reflect the sky on the slopes and add foam on crests. The game now does the same with a wave map
  it generates itself (sine waves whose wavelengths divide the tile, most energy with the wind).
  Looking straight down there is no sun-glitter patch, which is why the earlier sparkle looked wrong.
- Shimmer came from shading the pixel-fine layer of the ground textures (a slope measured between
  neighbouring pixels changes every frame as the ground scrolls). Relief now uses only the broad
  layer. Nothing was blurred to fix it.
- Cities are decided per 32-unit block (`block_urban`, mirrored in `TerrainBackground`), so their
  edge is always a street. Blocks below 0.93 are suburbs.
- A destroyed boss hands its model to the view (`EV_BOSS_DEATH`), which plays the break-up; the
  simulation has already removed it, so the sequence cannot affect play. The results screen waits
  2.4 seconds longer after a boss. Enemy bullets are cleared at the moment of death.
- The acid and fire pattern is fixed to the ground instead of seeded from the blob's position,
  which had made it jump whenever the blob crossed a whole unit.

## 2026-11-29: Designed maps (owner: "use a real map, not procedurally generated")
- Owner chose: build the format and loader, and make the first map with an offline layout tool.
  Real places (OpenStreetMap) and hand-painting remain possible later with the same format.
- A map is a layout file (towns, water, roads as lines) baked into two images. The images hold
  distances, not shapes: distance to the shore, and distance to the nearest road's centre with
  that road's width. Edges therefore stay sharp at 4 pixels per unit, and files are under 1 MB.
- Roads are measured per kind and the one whose edge is nearest wins, so a lane joining a highway
  does not pinch it. Road distance is stored as a square root to keep precision near the centre.
- Town streets stay on the 32-unit grid so the existing box buildings line up with them; only
  highways and lanes curve. Buildings are placed from the map (built-up, off roads, off water).
- The map only replaces where things are. Textures, relief, water, clouds, building detail and
  shadows are the same code as before. In the shader `rules` is 0 on a mapped stage and switches
  off every rule-made road, street and bridge.
- Stage 1's map is 3,200 units long; about 2,300 are flown before the stage ends. Past either end
  the map's last row repeats.
- Not done: the other ten planet stages still use the rules; the sea on a map is drawn like wide
  river water, not with the wave map the ocean stage uses; no roundabouts or interchanges on maps.

## 2026-11-29: Stage 1 from OpenStreetMap (owner request)
- The owner asked for the area "around Dragomelj, up along the A1" and allowed OpenStreetMap as
  the source. Google and similar maps were ruled out earlier for licensing.
- A stage is a straight strip but the motorway bends, so the corridor is unrolled along a heavily
  smoothed copy of the motorway's path (a 4 km smoothing window). The motorway therefore still
  sways a little on the map, and shapes are slightly sheared where the real road turns.
- Scale: 7 metres to a unit, so the strip is about 1 km by 22 km.
- OSM maps a motorway as two carriageways; only the one running in the direction of flight is
  kept and the game's highway width stands for both. Primary to tertiary roads and ramps are
  "street" (marked), residential and unclassified roads are "lane" (unmarked).
- Buildings are not taken from the map (tens of thousands at this scale would be specks). The
  game places its stand-in buildings in the built-up outlines, clear of roads and water.
- Meadows are left as grass; only farmland and orchards get the field pattern.
- Licence: the layout and baked images are derived OSM data under the ODbL; credited in
  `assets/CREDITS.md` and the README. The game code stays GPL-3.0.
- Open: the stage is still called "Coastal Approach" though this place has no coast; railways
  are not drawn; the other planet stages still use the rules.

## 2026-11-29: Real hill shading and the climb-out (owner request)
- Real terrain is used for shading only ("level 1" of the plan put to the owner): slopes from
  SRTM, exaggerated five times, are added to the slope the ground shader already lights. The
  ground stays a flat sheet. Real 3D hills ("level 2") would need the heights flattened or the
  ship flown higher, because the hills here rise more than the ship's height above the plain.
- Slopes are stored, not heights: 8 bits of height over 400 m would band, slopes do not.
- The climb-out is a level option handled in the simulation (`climb` 0..1): controls locked,
  weapons safe, ship invulnerable, ground speed up to six times. The view pitches and enlarges the
  ship and whites out. It starts 0.9 s after the stage is cleared so pickups can still be taken,
  and the results wait two seconds longer.

## 2026-11-29: Real ground colour and more ground kinds (owner request)
- The satellite picture (EOX Sentinel-2 cloudless 2016, CC BY 4.0, about 10 m a pixel) is far too
  coarse to show as the ground, so it is used as a tint only: the picture is divided by its own
  average, blurred a little and multiplied into the ground colour at 85% strength. Detail still
  comes from the game's textures. The 2016 set was chosen because it is the one EOX licenses
  CC BY; the later years are non-commercial.
- Roads, buildings and water in the picture are masked out and filled in from the surrounding
  ground before it is stored, otherwise the real roads would show as pale ghosts beside the
  drawn ones (the two never line up exactly).
- With real colour the rule-made field grid is switched off: the picture already has the fields.
  Crop rows are not drawn along the real field edges, because the map data has no outline for
  each field (farmland is mapped as large areas).
- Extra kinds come from OSM tags: meadow and grass; orchard, vineyard and plant nursery; quarry,
  bare rock and construction; parking and other paved areas. Scrub is drawn as woods.

## 2026-11-29: 3D trees (owner request)
- One MultiMesh of up to 10,240 trees on a 2-unit grid (80 by 128 cells, the area the buildings
  cover), streamed row by row like the buildings. One 56-triangle mesh serves both kinds: the
  vertex shader shapes it into a broadleaf crown or a cone (`tree.gdshader`).
- Trees are drawn unlit with the ground's own sun, so they match the ground rather than the lit
  ships. Each has a soft oval shadow on a second MultiMesh.
- Placement reads the map's baked images on the CPU (woods, built-up, water, roads, orchards), so
  it needs a designed map. Rule-made stages keep painted woods; giving them trees would mean
  repeating the shader's noise in GDScript.
- Trees are far larger than life (a crown is about 2 units, 14 m at the map's scale, and woods are
  planted far more thinly than real ones), in keeping with the stand-in buildings.
- Cost measured at 3440x1440, 8x MSAA, 150% scale: 419 to 399 fps average on stage 1.

## 2026-11-29: Real building outlines (owner request)
- This reverses the earlier choice not to take buildings from the map. With real colour and trees
  in, the stand-in boxes on a grid were the least real thing left.
- Footprints are fitted in the tool, not the game: unrolled with the corridor, enlarged (1.4 times
  for a house, tapering to life size at about 3,000 square metres), moved off the game's wider
  roads along the slope of the baked road distance, and dropped if still on a road or in water.
  Outlines under about 27 square metres are left out.
- Heights come from `building:levels` where mapped, otherwise from the kind and size of building,
  times 1.35.
- The game turns the list into one mesh per 64 units of stage (plus one for shadows) when the
  stage first loads, and keeps them with the map. Walls are extruded; a four-cornered house gets
  real roof slopes, any other pitched roof is a flat top shaded as two slopes about its long axis.
- Shadows are the convex hull of the outline and the outline moved away from the sun. That fills
  the inside corner of an L-shaped building, which is hidden under the building or barely seen.
- Drawn unlit with the ground's sun (`real_building.gdshader`), like the trees.
- Cost at 3440x1440, 8x MSAA, 150%: 399 to 392 fps average.
- Not done: rule-made stages keep the boxes; roof colours are random, not the real ones.

## 2026-11-29: Asteroid craters (owner request)
- The owner suggested SSAO. SSAO only darkens hollows in the real shape and goes off with the
  Shadows setting, so it carries only the few large craters; the many small ones are drawn by
  `rock.gdshader`, which tilts the surface normal so the real sun lights the rims.
- Small craters come from a 3D grid of cells over the rock, in two sizes. No crater reaches more
  than half a cell, so only the 8 cells round a point are checked. The first version checked 27
  and cost 134 fps on stage 2 (467 to 333 at 3440x1440, 8x MSAA, 150%); this one costs about 60.
- The rock mesh went from 48 by 28 to 72 by 44 segments so the large craters have clean rims.

## 2026-11-30: Raised ground, tried on the open-sea stages (owner request)
- Chosen as the trial because nothing but the land has to follow the surface: no roads, rivers
  or buildings. The island shape is noise in the shader, so no map is needed.
- The shape lives in one shared file, `ground_height.gdshaderinc`, used by the ground, the trees
  and the ship shadows, so the three cannot disagree. Land rises 58 units per unit of the island
  value above the shore, eased in over the beach: hills reach about 13 units, a little over a
  third of the ship's height above the sea (34).
- The ground mesh is 6-unit squares. It slides with the scroll by up to one square and jumps
  back, so every corner stays on the same spot of ground and the hills do not ripple.
- Finer squares cost more than expected: with 8x MSAA every triangle edge is shaded twice by
  the (heavy) ground shader. At 3440x1440, 8x MSAA, 150%: flat 326 fps, 2-unit squares 265,
  4-unit 287, 6-unit 298. The trees cost about 8 of that.
- Trees: every grid place has one and `tree.gdshader` keeps those in a wood and lifts them,
  because the island shape is not known to the scripts. No tree shadows on islands.
- Clouds are painted by the ground shader. Over raised ground they are looked up where the line
  of sight meets sea level, which keeps them level; trees work the same out at their corners.
- Shading still uses the old exaggerated slope (about 2.6 times the real one); it was tuned by eye.
- For stage 1 later: the same mesh and shared-file approach would work with the SRTM heights in
  a texture, but roads, rivers, real buildings, bridges and their shadows must then all be lifted.

## 2026-11-30: London for stage 5 (owner's choice: east to west along the river, with landmarks)
- The owner picked London from a shortlist. The line followed is the Thames, but the first legs
  cut straight across the two peninsulas the river loops round, which puts the O2 and Canary
  Wharf under the ship instead of off to one side.
- Scale: 4.5 m per unit was tried first and the river took half the playfield; 6 m gives banks
  on both sides. Houses are drawn 1.15 times life size.
- The stage is longer than its boss fight is predictable. The map is 4,600 units, enough for a
  boss fight of about three and a half minutes; after that the rule-made city takes over.
- Landmark models are plain shapes (boxes, posts, domes, a torus) with one colour each, unlit
  like the buildings, in `landmarks.gd`. They are generic kinds ("glass_spire", "big_wheel"), so
  another city can reuse them. Their places come from the map, not from typed-in coordinates.
- Cost at 3440x1440, 8x MSAA, 150%: 394 to 356 fps average. The building meshes take about 0.4 s
  to make the first time the stage loads.
- Not done: street lamps along the real roads (the dusk look has them only on rule-made streets);
  railways and stations; St Paul's and the City towers lie outside the strip.

## 2026-12-01: Bloom on the Sava; growth as placed, solid things (owner request)
- The owner chose the Sava (Lake Bohinj to Ljubljana) so the four ground stages show one land
  getting worse, and asked for the growth to be part of the world: small areas sending tendrils
  out at first, then larger, merged, with longer tendrils.
- Growth is generated by the map tool, not by noise in the shader, because tendrils need real
  geometry and must know about roads and water. One number (`level`) drives the count and size
  of sites and the reach, width and branching of tendrils. Tendrils random-walk, are pulled
  along any road within 9 units, and turn away from water.
- The same image feeds everything that must agree: the ground (colour, raised mounds, sickly
  land), trees and buildings (lifted and darkened) and ship shadows. Mounds use the raised-ground
  mesh first made for the islands; `growth_rise` in `ground_height.gdshaderinc` and
  `_growth_rise` in `terrain_background.gd` must stay the same sum.
- Tendrils are low arched tubes and pods are squat part-spheres, built into meshes per 64 units
  when the stage first loads. Trees caught by the growth are kept and darkened, not removed.
- Cost at 3440x1440, 8x MSAA, 150%: 443 fps average with the old endless ground, 359 with the
  map, trees, buildings and growth. The amount of growth makes no measurable difference (357 at
  level 0.55).
- The stage's old `corruption` number still paints scattered creep beyond the ends of the map.

## 2026-12-01: Skin for the growth (owner: "too smooth, do what we did for the asteroids")
- Same method as the asteroid craters: cells in space, each holding a blister (dome) or a pore
  (pit with a lip), only the 8 cells round a point checked, two sizes, their slopes tilting the
  normal. In `growth.gdshader` for pods and tendrils (3D cells) and as `tissue_skin` in
  `terrain.gdshader` for tissue on the ground (2D cells feeding the height the sun shading uses).
- The first sizes were too small and read as glitter; features are now 0.25 to 0.5 units across.
- Cost at 3440x1440, 8x MSAA, 150%: stage 6 359 to 356 fps; the heavy test level 357 to 344.

## 2026-12-01: The hive's floor (owner: "let's fix that")
- Stage 9 has no land, so nothing from the map tool applies. Its floor shape is `hive_rise` in
  `ground_height.gdshaderinc`, made of sines only so that `_hive_rise` in `terrain_background.gd`
  gives exactly the same height for pods and cords without reading anything back from the GPU.
- Pods and cords are generated in `_hive_growth` from a fixed seed, for 7,000 units of passage,
  and reuse the tendril and pod meshes and the `growth.gdshader` of the mapped stages.
- The walls used to be only a darkening at the very edge of the screen (the ground is visible
  to about 52 units either side; they started at 46). They now start at 22 and are full at 50.
- Cords are laid on the highest floor point within half a mesh square, because the floor mesh
  (6-unit squares) is coarser than the ribs and a cord on the true floor dipped under the drawn one.
- Cost at 3440x1440, 8x MSAA, 150%: 450 to 366 fps average.

## 2026-12-02: Bloom 5 over Ljubljana, and its frame rate
- First build: growth level 0.85 gave 20,194 tendrils and 281 fps average with 1% lows at 253
  (3440x1440, 8x MSAA, 150%), too close to the owner's 240 cap.
- Measured by switching parts off: pods and tendrils cost 26 fps, trees 5, the 13,263 buildings
  nothing measurable. The rest is the ground shader (tissue skin over three quarters of the
  screen) and the raised-ground mesh.
- Two trims, both only where the growth level is above 0.7: tendrils branch once instead of
  twice (5,480 tendrils; the extra generation was hidden in the mass anyway), and
  `growth.gdshader` leaves out its second, finer layer of skin marks (`fine_skin`). Result 302 fps
  average, lows 277.

## 2026-12-02: Pools land (owner: "fix the pools")
- I had told the owner that pools were not tied to where the growth is. Looking at the code, the
  larger problem was that a "pool" never landed at all: it was a slow persistent bullet that flew
  straight on for its seven seconds.
- Now: flight time = distance to the ship when fired / its speed (0.45 to 2.6 s), kept in the
  bullet's `turn` field. After that its velocity is (0, scroll speed * ground rate), set every
  step so it follows changes of scroll speed. Ground rate = the level's `ground_speed_scale` *
  0.864, the share of its own speed at which the ground (34 units below the ships) crosses the
  playfield under a camera 217 units up. The camera's 10 degree tilt is ignored, so a landed pool
  slides against the ground by a few units over its life.
- This is a change of play, not only of looks: a pool no longer sweeps across the field; it
  denies the place it was thrown at for the two seconds or so the ground takes to carry it off.
  Bloom throwers, the Brood Mother and the Root Mind use it, and Pyre's fire. Not re-balanced.
- The view tells a landed pool by its velocity (straight down the screen) and draws the scar on a
  square 1.4 times larger; the pool itself, and what hurts, stay the same size.
- Pools still land wherever they are thrown, clean grass included. Tying them to the map's growth
  would mean the simulation reading the map, which it does not do.

## 2026-12-02: Armor and reactor branches are no longer exclusive (owner request)
- The owner pointed out that weapons, shields and specials could all be bought and then chosen
  between, but armor and reactors forced a one-way choice of branch. The `excludes` entries were
  removed from `armor.json` and `reactors.json`; nothing else was needed, since the shop already
  lets any number of items be owned and one per slot fitted.
- The `excludes` rule stays in the shop code and the schema for mods, with a test of its own.
- Effect on the economy: a branch is no longer a commitment, only a cost. Not re-balanced.
- Hull damage carries over when armor is swapped: the new plating starts with the same number
  of points missing.

## 2026-12-04: Pyre on the Aude; fire placed on the map (owner's choice of place and request)
- The owner chose the Aude valley ending at Carcassonne from three suggestions, and asked for
  the fire to be put on the map as Bloom's growth was, looking like real lava and fire.
- The tool's growth step has a second kind. Rifts are strings of overlapping rounds along a
  wandering line; flows steer by the relief image's slopes and end where they meet water.
- Lava lies in the ground: no raised mounds, so these stages do not need the fine ground mesh.
  It is drawn by `lava()` in `terrain.gdshader` and added as light after the stage's brightness
  and the sun shading (`glow_add`), so it shines; the cloud layer hides it.
- The first `lava()` used gradient noise and cost too much where a whole river was lava: 1% lows
  of 235 and 222 fps on the second and third stages (3440x1440, 8x MSAA, 150%). With value noise
  the lows are 274 and averages about 320.
- Trees inside lava are not drawn; scorched ones are charred, and about half of those are alight
  (chosen by where they stand). Flames are small swaying shapes drawn as added light, with a
  disc at the foot because a hollow shape seen from above is only a ring.
- On a map with placed fire, water stays water unless the stage's look has a lava `water_color`
  (the old rule turned every river on a crust world to lava, which was wrong for the first stage).
- Carcassonne's walls are a model placed by hand; the houses inside are the map's own.
- Not done: the fourth stage (inside the rift) and the fifth (the Throne World) are unchanged;
  hazards and enemies are not tied to where the lava is.

## 2026-12-05: Fire, second try (owner feedback on the first)
- The owner marked the lone flames as wrong ("yellow balls jumping up and down") and a dense
  cluster of them as better. A single flame seen from straight above is a dot, and its height
  pulsing reads as bouncing. Clusters stay (40% of rifts, 26 to 44 flames within 4 units, with
  the pulsing reduced); the rest are removed.
- Fire is otherwise drawn in the ground shader, where it can have shape: noise layers sliding
  past each other make tongues in a band outside the lava's rim, switched on in stretches by a
  slow mask so the edge is not outlined all the way round.
- Heat shimmer is done by looking the ground up slightly to one side near lava (0.3 units,
  wavering). It bends the ground, the lava and what is painted on them, not the trees, buildings
  or ships above. A true screen-space shimmer would need a copy of the screen each frame, which
  at 3440x1440 and 150% is costly; not done.

## 2026-12-05: Heat shimmer for trees and buildings (owner request, as an option)
- Tried first as the owner asked: a sheet above the treetops that redraws the screen behind it
  slightly displaced (screen and depth textures, ships excluded by depth). It worked, but copying
  the screen each frame cost about 45 fps at 3440x1440, 150%, 8x MSAA (305 to 260 average) and
  took the 1% lows to 230, under the owner's 240. Removed.
- Kept instead: `heat_bend()` in `ground_height.gdshaderinc` gives the shift for a ground
  position; the ground looks its picture up that far to one side and the tree and real-building
  shaders move their points the opposite way. Everything on the ground wavers together for
  about 6 fps (299 and 306 average, lows 264).
- Ships are left out on purpose: they and their shots must stay sharp to play, and they fly 34
  units (about 240 m at the map's scale) above the lava.
- Not wavering: landmarks, flames, and the square shadows of buildings.

## 2026-12-05: The Throne World (owner request: infernal buildings, lava, spires, real terrain)
- No real place: it is made up, like the hive. Its land is `hell_h` in
  `ground_height.gdshaderinc`, sines only, mirrored as `_hell_h` in `terrain_background.gd` so
  buildings can be stood on it. Lava fills everything below one level (about a fifth of the
  land); rock rises up to 13 units above it.
- The theme `pyre_throne` has `"hell": 1`. That switches off the rule-made city, river and box
  buildings and the scattered crust, and draws rock and lava in their place (the `lava()` and
  shore-fire code of the Aude stages, fed by height instead of by a map).
- Buildings are generated from a fixed seed for 9,200 units and built into meshes per 64 units
  once (`_hell_world_meshes`), from one primitive, a tapering many-sided post that can lean and
  be capped. `hell_building.gdshader` draws them: slits of fire in walls, molten caps, lava
  light from below, heat shimmer, clouds over them. Nothing is taller than 21 units above the
  lava, so all stay below the ships.
- Cost at 3440x1440, 8x MSAA, 150%: 325 fps average, lows 291.
- Not done: the boss and enemies are unchanged.

## 2026-12-05: Marks on the Throne World's rock (owner: "something like the asteroids got")
- `rock_marks` in `terrain.gdshader`: cells holding a crater or a boulder, four cells looked at
  per point, three sizes (radii of about 3 to 5, 1 to 2 and 0.3 to 0.6 units), feeding the height
  the sun shading uses and the rock's tone. Shading only: the ground mesh is 6-unit squares and
  the cell picking cannot be repeated exactly in GDScript, so the craters are not in the shape.
- The first try also lit the floor of many craters, which came out as a field of orange dots;
  now only a few of the largest glow, dimly.
- Cost: 325 to about 293 fps average on this stage.

## 2026-12-05: Through the Rift (owner: "stage 14 it is... make the molten lava look good")
- `lava()` in `terrain.gdshader` now breaks the cooled crust into plates: the nearest two of a
  scatter of points (nine cells looked at) give the plate and the distance to the seam, which
  glows. Still value noise only; the gradient-noise version tried earlier cost too much.
- The "hellscape" look is no longer the hive's floor recoloured. `rift_world` with `rift_f`,
  `rift_wall`, `rift_slab` and `rift_rise` in `ground_height.gdshaderinc` (sines only, mirrored
  in `terrain_background.gd`) give slabs about 2.6 units high and walls up to 18.
- Whirlpools are spiral arms of heat worked out from the angle and distance to the eye. The
  first try turned the lava's picture by an angle that grew with time, which wound it up into
  thin lines after a while.
- Spikes, wall needles and fire fountains are band meshes kept between plays (`_rift_meshes`).
- Cost at 3440x1440, 8x MSAA, 150%: stage 14 317 fps average, lows 270. The new lava on the
  Aude stage 12: 301, lows 273; Throne World 288, lows 259.
- Judged from stills only (straight down and tilted); the motion has not been watched.

## 2026-12-06: Real hills, a trial on stage 11 (owner: unsure it is worth the cost; try it)
- `tools/osm_to_map.py pyre1 --hills` writes `<map>_hills.png` (recipes with `"hills": True` also
  write it on a full build). The game flies level, so what is kept is the height above the
  valley floor at each point along the way (lowest ground of each row across the strip,
  smoothed along it), divided by the 98th percentile and raised to the power 0.7 so low slopes
  show and the heights are squeezed, then blurred by 3 units because the ground mesh is 6-unit
  squares. `--hills` rebuilds it from the 8-bit heights in the relief image (about 5 m steps,
  smoothed away by the blur).
- `hill_rise()` in `ground_height.gdshaderinc` is added inside `growth_rise()`, so everything
  that already followed the growth's mounds follows the hills; `_hill_rise()` in
  `terrain_background.gd` reads the same image for buildings and fire. Tree and building
  shadows gained a vertex lift. Building and flame meshes kept with the map are kept apart for
  hills on and off.
- 22 units at most: the ships fly 34 above level ground.
- Cost at 3440x1440, 8x MSAA, 150%: 306 fps flat, 302 to 304 with hills (lows 277 and 270 to
  276): within the noise of the measurement.
- Result: straight down, a still picture with hills is nearly the same as one without; the
  slopes were already shaded from the real heights. What hills add is the ground sliding at
  different speeds as it scrolls, which stills do not show. Tilted shots confirm the shape.
- Not done: landmarks do not follow the hills (stage 11 has none); fire patches that land on
  the ground are drawn at level ground; other stages have no hills image.

## 2026-12-06: Hills rolled out (owner: "roll it out to the other stages where it's applicable")
- `python tools/osm_to_map.py all --hills` makes the hills for every map with a relief image;
  a full build of any recipe writes them too unless it says `"hills": False`.
- The height is scaled by sqrt(98th percentile / 350 m), at most 1, so the Ljubljana basin and
  the plain before Carcassonne are not blown up to the height of the Aude gorge.
- Water is pinned: the first bake lifted lakes and rivers by up to 9 units where they were not
  the lowest ground of their row. The rise is now multiplied by a smooth ramp over 12 units
  from the nearest water in the map's ground image.
- Landmarks are lifted by the hill under their centre. Growth meshes kept with the map are
  kept apart for hills on and off, as buildings and flames are.
- Frame rate at 3440x1440, 8x MSAA, 150% (average, lows): stage 1 382/335, 6 353/317,
  7 313/285, 8 302/271, 10 298/271, 12 287/264, 13 294/269.
- Checked in tilted stills only, one spot per stage.

## 2026-12-06: Flicker on raised ground (owner's video of stage 6)
- The ground shader slides the fine mesh by `mod(scroll, grid_cell)` so each corner stays on the
  same spot of ground. `grid_cell` was only set inside the `if _fire:` block of `setup()` (a
  slip when the fire stages were added), so everywhere else the shader used its default of 2
  on a mesh of 6-unit squares: the mesh corners moved to new spots every 2 units of scroll and
  the surface between them changed shape, most on steep slopes such as stream banks.
- Found by recording the game with `--write-movie f.png --fixed-fps 120`, lining consecutive
  frames up by the scroll and looking at what was left: a step every 2 units, along the stream.
  After the fix the same stretch has none.
- The shader's default `grid_cell` stays 2; it is now always set when the mesh is fine.

## 2026-12-06: Real models, built by scripts (owner: "let's start with 1")
- Choice: models written as Python scripts for Blender, not downloaded packs. Free packs do not
  cover three factions that must look this different, would not match the sizes and mounts the
  levels are built on, and bring licences to track. A script per model can be tuned by number
  and rebuilt in seconds, and everything stays our own work under the game's licence.
- `tools/models/shipkit.py` holds the part makers (loft, plate, tube, lathe, limb, ball, box);
  `tools/models/build.py` one function per model. Models are built nose forwards (+Y in
  Blender) and `finish(face_back=True)` turns enemies to face down the screen.
- Each model keeps the footprint, colours and glow placement of the placeholder it replaces,
  so hitboxes, readability and the faction looks carry over. Placeholders stay in the code as
  the fallback when a file is missing.
- The hull shader is put on loaded models by `"surface"` in the manifest: materials that do not
  glow are swapped for the shared hull material with the same colour, metal and roughness.
  That is why the models need no textures.
- Boss models put a platform, cup or socket under each mounted part, at the positions in
  `data/enemies/*.json`. Moving a mount means changing both.
- Cost: 600 to 3,000 triangles for ordinary enemies, up to 8,700 for a boss. Normal play is
  unchanged (stage 12 at 3440x1440, 150%, 8x MSAA: 286 fps, lows 266, as before). The debug
  stress swarm loses about 3% (265 to 257 fps on Frontier 4).

## 2026-12-06: Clouds over buildings (owner's video of stage 5)
- The cloud layer is not an object: the ground paints it, and things standing on the ground
  repeat the same lookup so they are hidden too. Buildings did the lookup at their corners
  ("clouds are soft"), which fails on a roof 30 units across with four corners: the cloud was
  cut along the walls. `real_building`, `hell_building` and `landmark` shaders now do it per
  pixel in `cloud_over()`, from the pixel's world position along the line of sight to level
  ground, and shade the cloud as the ground does. Trees and growth keep the per-corner lookup:
  their corners are close together.
- Landmarks had no cloud at all; their materials are now registered with `_put_under_clouds`.
- Cost: none measurable (stage 5: 334 to 333 fps; stage 13: 285 to 285).

## Balance pass (2026-12-06)
- Measured two ways: `toolsalance.ps1` (arithmetic) and the new `toolsalance_sim.ps1`, which
  flies the campaign headless with a simple pilot (scores 37 nearby spots by incoming shots,
  hulls and gun alignment 60 times a second; releases a charged railgun). The pilot is
  deterministic. Its kills, clear and boss times and credits are trustworthy for comparing
  equipment; its damage taken is not a measure of how hard a stage is for a person: it looks
  only half a second ahead, does not know homing shots turn, and wanders into pools.
- Weapon tiers now grow by about 1.3 to 1.6 times a step in every family. Before, chaingun and
  autocannon gained their second barrel at tier 4 on top of a damage rise (2.3 and 2.7 times),
  and the laser's tier 4 beam was below its tier 3 bolts at half power.
- Phaser set above the plain curve on paper (95 to 390) because its sweeping beam is on any one
  target only part of the time; flown alone it is still the slowest boss killer, as a crowd
  weapon should be.
- Railgun, particle, shields, armor, reactors and prices left alone. Railgun alone is the best
  boss killer and the worst against swarms, as designed. The shopping pilot reaches tier 3 by
  the start of the Bloom, tier 4 by its end and tier 5 during the Pyre, and ends with about a
  third of a full ship's price unspent: prices and pay fit.
- Pyre resistance 0.6 to 0.45: with 0.6, kinetic and explosive did 0.4 against 1.1 for energy
  (2.75 times); the Bloom's own spread is 1.7 times. Now 2 times.
- Not changed, waiting for a person's judgement: how hard the stages are. The pilot takes next
  to nothing on stages 1 to 6 and by far the most on stage 14.

## Sound effects (2026-12-06)
- Made in code and written to files by `game/tools/render_sfx.gd` (3 seconds for all 81),
  not synthesised at startup as before: richer sounds would have cost seconds of loading, and
  files can be measured and replaced one by one. The old built-in tones stay as the stand-in
  for a missing file.
- Judged by measurement only, since the author cannot listen: per file the peak, loudness of
  the loudest 50 ms and how the energy is spread over the bands (first versions of the
  explosions, flak and rail had 85 to 95% of their energy under 120 Hz, which small speakers
  cannot play; now 35 to 65%), and whole play sessions recorded with `--record-audio=file.wav`
  under the dummy audio driver (silent). Before: -31 dB RMS overall, music 6 dB over the
  effects. After: about -24 dB, steady gunfire near -26 dB whatever the weapons, peaks at 0.8,
  nothing clipped.
- `Sfx`: 20 short voices and 6 long ones (a boss explosion must not be cut off by gunfire),
  `AudioStreamPlayer2D` with no distance falloff for left and right placement (measured: up to
  4 dB between the channels), held sounds through `Sfx.hold()`, a compressor on the "Sfx" bus
  and a hard limiter on the master.
- Enemy fire has no event in the simulation; the bullet pool counts every bullet it is given
  (`spawned`) and the game plays one soft sound per volley, at most every 0.06 s.
- Music left for a later round, after the effects have been heard.

## Music (2026-12-09)
- The code-composed loops (15 to 23 seconds, almost all bass) are replaced by five recorded
  tracks from OpenGameArt, all CC0, chosen by the owner by ear from a shortlist: the author
  cannot listen, and blind composing was the worse bet. Sources and authors are in
  `assets/CREDITS.md`. `render_music` and its output are removed.
- The tracks differ by 13 dB in loudness as downloaded (-11.0 to -24.2 LUFS, measured to
  BS.1770). They are not re-encoded to fix that; each manifest entry's `volume` brings it to
  -18 LUFS, and `Music` now applies that volume (it ignored it before). Recorded in the game,
  the four that can be reached without a fight measure -27.8 to -28.8 LUFS at default settings.
- The stage-clear jingle dips the music to about a third for two seconds (`Music.dip`).
- Same day, at the owner's request: the settings offer New or Classic for effects and for
  music separately. Classic is data, not code: each manifest entry may carry a `classic` block
  (a built-in tone or a file, with its volume), and an entry without one is silent in classic
  mode, as those sounds did not exist. The old loops are back in `assets/audio/music_classic`
  with `render_music` to remake them.

## 2026-12-10: Walls that close in (stage 9)
- A level's `walls` is a list of `{t, half_width}`. The times are turned into distances along
  the passage at load, with the level's own scroll speed, so the walls are fixed to the passage
  and come down the screen at the ground's speed: the way is narrower at the top of the screen
  before it is at the bottom. `GameSim.wall_edge()` is the one formula for both the rules and
  the picture.
- The rules read the walls from a table of 48 rows across the screen, filled once a step, so the
  bullet loops pay one table look-up per shot. A level without walls pays nothing.
- Walls push and do not hurt. Being crushed against a wall by enemy fire is punishment enough,
  and the ship is steered by the mouse, where a brush with a wall is too easy.
- Waves are not rewritten for the narrow part: a spawn's x is scaled by how wide the way is at
  the top of the screen when it arrives, and enemies are held between the walls after that.
- `PassageWalls` builds one mesh for the whole stage from `wall_edge()` and only slides it each
  frame. It uses `growth.gdshader`, as the pods do. It costs nothing: with the walls at their
  narrowest the stage ran at 392 fps against 360 without (3440x1440, 8x MSAA, 150%), because
  the walls cover part of the dearer floor.

## 2026-12-12: Landed pools on hills
- What "ignores the hills" meant: a landed pool moved at the speed level ground crosses the
  playfield. A hill is nearer the camera and crosses faster (216 / (250 - rise) of the ground's
  own speed), so the pool slipped back over it.
- The rules still do not read the map. The view hands them `ground_rise`, a function that
  follows the line of sight through a playfield point down to the ground and returns its height
  there (`TerrainBackground.rise_under`). With no view, or with "Real hills" off, the ground is
  level as before. The pool's place when it lands, its size and its damage are unchanged; only
  how fast it is carried off differs, by up to about 10 percent.
- It also holds on growth mounds and on the hive, hell and rift floors, which use the same height.

## 2026-12-12: Lamps on real roads
- The road image only knows how far a point is from a road, not how far along it, so the
  ground shader cannot space lamps itself. A first try used the centre-line dashes as the
  spacing; that gave short orange bars on streets and nothing on lanes.
- `tools/make_lamps.py` reads `<level>_map_roads.png` and writes `<level>_map_lamps.png`, a grey
  image of where the light falls. It keeps a centre-line point wherever no lamp is nearer than
  7 units, finds the way out of the road by trying twelve directions, and puts the spot 0.8
  units outside the edge. No map data is fetched. The shader adds one texture read where the
  stage has the image and its look has `street_light`.
- Cost at 3440x1440, 8x MSAA, 150%: 347 fps with and without.

## 2026-12-12: The colour-blind palette, measured
- Still not checked by a colour-blind person, but no longer unchecked: `tools/palette_check.py`
  simulates protan, deutan and tritan sight (Machado et al. 2009, full severity) and prints the
  Lab distance of the nearest pair between the player's shots, enemy shots and ground hazards.
- A third hue cannot be had for red-green blindness, which leaves one colour axis (blue to
  yellow) and lightness. Hazards are therefore red: it reads as a dark yellow-brown, apart from
  blue by hue and from the bright orange and yellow shots by lightness. A pool is also told by
  its shape and edge.
- Pickups were left alone: each has its own symbol on a dark tile.
- A test fails if an enemy shot sprite has no entry in the palette.

## 2026-12-12: Stepped shores (owner: "can we make this look smooth?")
- A map's ground image keeps the distance to the shore in its alpha. `make_map.py` made it from
  a mask of whole pixels as (distance inside) - (distance outside), which jumps by a whole pixel
  across the shore and follows the mask's staircase. Quays and banks are drawn at a set distance
  from the shore, so they showed the steps, three or four screen pixels each at 3440x1440.
- `tools/smooth_shores.py` closes the jump (half a pixel off each side) and blurs the distance by
  1.6 pixels. It was run on the nine existing ground images, so no map data had to be fetched
  again, and `make_map.py` now does the same for new maps. Sharp corners of docks are rounded by
  about half a unit; very narrow streams are a touch narrower.

## 2026-12-13: Endless mode (owner: "keep it and make it available to the player")
- The hidden `sandbox` set stays the endless level; `--demo` and the benchmarks still use it.
- Whose ship: the newest save's, loaded as a copy and never saved back (it runs as quick play).
  No credits are earned, so endless mode cannot be used to buy the campaign's gear early.
  Without a save the ship is the quick-play one (Pulse Laser I, Chain Gun I, Bulwark I).
- Waves are copied from Shipyard, Spore Storm and Burning Continents (their first 38 seconds,
  bosses left out) instead of written anew: they are known to work.
- Health alone growing per round made late rounds long but not dangerous, so damage grows too
  (`damage_scale_per_loop`, new). 1.3 and 1.12 are first guesses, not tuned by play.
- Death: `GameSim.restart_on_death` is false in endless mode; the game shows the summary when
  the 2.5 second death pause is over. The best run lives in the profile file (`endless_best`),
  not in a save slot. Test runs (`--endless`) never write it.

## 2026-12-13: Endless pace, high scores, exit crash
- "Faster each round" (owner) is read as: each round runs faster than the one before. Only the
  enemy side's clock is wound up (`GameSim.pace`, level key `speed_scale_per_loop`): waves,
  enemy movement, enemy fire and enemy shots, and the ground with them so fire patches still
  lie still on it. The player's ship, weapons and recharge keep real time, otherwise speed
  would help the player as much as it hurts. 1.1 per round, capped at 2.5, is a first guess.
- High scores live in the profile (`endless_scores`, ten kept), not in a save slot: they are
  about the player, not about one campaign. The old single `endless_best` is read as a list of one.
- Exit crash: `AssetLibrary` keeps model templates as nodes outside the scene tree, so the
  engine never freed them; in the release build they outlived the renderer and the process
  died with an access violation (or heap corruption) on the way out. Windows Error Reporting
  then held the process for 3 to 5 seconds. `AssetLibrary._exit_tree` now frees them and the
  static mesh and material lists. How to check: time the exit of `build\purge.exe`, and look
  for "Application Error" entries for purge.exe in the Windows event log.
