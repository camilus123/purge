# purge: design document

Living document. The original brief is `GAME_BUILD_INSTRUCTIONS.md`; its tables of starting
content (tech tree, enemies, level sets) remain the reference until they exist as data files, at
which point the data files are the truth. Decisions and their reasons are in `DECISIONS.md`.

## 1. The game

An original top-down vertical scrolling shooter. The level scrolls forward on its own, the player
flies one ship with the mouse, destroys scripted waves, and spends credits on upgrades between
stages. Only the genre and mechanics come from classic PC shooters; every name, ship, weapon,
sound, layout and level is our own.

### Pillars

1. **Mouse-driven, responsive flying**, precise at 240 Hz.
2. **Meaningful shop choices**: branching upgrades with real trade-offs.
3. **Power management in combat**: the wheel shifts reactor power between shields and weapons.
4. **Everything is data**: JSON files the owner can edit without touching code.
5. **Looks good and runs fast**: modern effects, readable bullets, stable 240 fps at 3440x1440.

## 2. Flow of a run

Main menu (Campaign or Single Set, difficulty Easy/Normal/Hard) -> shop with starting credits ->
stage (auto-scroll, scripted waves, mini-boss or boss) -> results with a line-by-line credit
breakdown -> shop -> next stage. On death the stage restarts with the loadout, armor, shields and
special ammo the player entered it with; credits from the failed attempt are dropped. A set is 5
stages; the campaign is every set in order (15 stages at launch).

## 3. Controls

| Input | Action |
|---|---|
| Mouse | Move the ship (relative by default, absolute optional) |
| LMB / RMB (hold) | Fire weapon 1 / weapon 2 |
| Wheel up / down | Shift power toward weapons / shields, 10% per notch by default |
| MMB | Special weapon |
| Esc | Pause (releases the mouse) |
| F3 | Debug overlay |

All bindings are actions in the input map and will be rebindable in the options menu.
In relative mode the mouse moves an invisible aim point; the ship chases that point, limited by
its maximum speed and acceleration, so engine and hull upgrades can change how it handles.

## 4. Ship systems

- **Reactor**: energy per second plus a capacitor (the weapon energy pool size).
- **Shield**: absorbs damage first; recharges after a delay, faster with more shield power.
  Three branches: Bulwark (big, slow), Flicker (small, fast), Mirror (reflects and bleeds).
- **Armor**: hit points and per-type resistances; never regenerates in a stage.
- **Weapon 1 / Weapon 2**: any primary weapon in either slot. Energy weapons (laser, particle gun,
  phaser) cost a lot of energy and scale strongly with weapon power. Kinetic weapons (railgun,
  chain gun, autocannon) cost little energy but have heat, spin-up, spread or slow fire.
- **Special**: one slot, limited ammo bought in the shop.

Damage types are Energy, Kinetic and Explosive; every enemy and armor has a resistance per type.
The formulas are listed in `DECISIONS.md` and their numbers live in `data/tech/power_model.json`.

## 5. Content plan

- **Tech tree** (Milestone 4): 3 shield branches, 6 weapon families, 6 specials, reactors with a
  Steady/Surge split, armor with a Heavy/Reactive split; 4 to 5 tiers each.
- **Set 1 "Frontier"**: mechanical faction above Earth-like worlds; balanced resistances.
- **Set 2 "Bloom"**: biological swarm; weak to kinetic and splash, some enemies regenerate.
- **Set 3 "Pyre"**: demonic technology; heavy units resist kinetic and explosive, fire area denial.
- **Stage backdrops:** most stages fly low over the surface so the ground is readable: towns, roads
  and grassland in set 1; the same world overgrown and infested in set 2; scorched, cracked and
  lava-streaked in set 3. Some stages (orbital approach, fleet blockade) stay in orbit.
- Stage 3 of each set has a mini-boss, stage 5 a multi-phase boss with destructible parts.

## 6. Technical plan

### Architecture

```
game/scripts/
  core/      settings, data loading, input actions (autoloads)
  sim/       fixed-step gameplay: player, weapons, bullet pools, enemies, spawner. No nodes.
  view/      3D presentation: camera, background, models, bullet MultiMeshes, effects
  ui/        HUD panels, debug overlay, pause menu (later: menus, shop)
```

- `main.gd` owns the loop: it feeds input into the simulation every physics tick (240 Hz) and the
  view draws an interpolated picture of the last two ticks every rendered frame.
- The simulation reports what happened through a flat event buffer (hits, explosions, shots); the
  view and audio read it. Nothing in `sim/` calls into presentation.
- Pools everywhere in hot paths: bullets are struct-of-arrays with swap-remove, enemies and enemy
  models are reused, effects are a fixed-size array.

### Rendering

- The world renders into a SubViewport sized `playfield pixels * render scale`, displayed centered.
- Perspective camera, 30 degree FOV, 10 degree tilt, so background layers get real parallax.
- HDR glow, emissive engines and bullets. Enemy bullets use a solid bright shape with a dark rim so
  they read on any background; player bullets are additive streaks.
- Background: procedural starfield and nebula shader plus a procedural planet (continents, clouds,
  atmosphere rim) that drifts with the scroll.

### Performance plan

- Budget 4.16 ms per frame. A `--bench` switch runs a fixed stress scene (many enemies, hundreds
  of bullets) and prints average fps, 1% low and worst frame, so every milestone has a number.
- F3 overlay: fps, frame-time graph, entity and bullet counts, draw calls, simulation time.

### Data and modding

- JSON under `data/`, loaded loose at runtime; a schema per type and a validator in Milestone 3.
- Assets by id through `data/assets.json`; `mods/` overrides by id or path; missing assets fall
  back to a visible placeholder.

### Testing

- Headless test runner (`tests/`) for damage and resistance maths, shield branches, the power
  split, credits, shop rules, save round trip and data validation, growing with each milestone.

## 7. Milestones

1. Questions and plan (done 2026-11-26)
2. Playable core (done 2026-11-26)
3. Data systems (done 2026-11-26)
4. Shop and tech tree (done 2026-11-26)
5. Set 1 complete (done 2026-11-28)
6. Set 2 complete (done 2026-11-28)
7. Set 3 complete (done 2026-11-28)
8. Polish and performance (done 2026-11-29)

## 8. To consider later

Ideas the owner asked to keep in view; none is scheduled.

- **A planet in more stages.** The photographed planet is only visible in the two orbit stages
  (Frontier 2 and 3). Candidates: the main menu backdrop, and one high-altitude stage each for
  Bloom and Pyre with the same globe tinted to look infested or burning. Needs a decision on
  which low-altitude stages would change, since it alters the look of the campaign.
- **Real ground elevation** (owner, 2026-11-29: "try later"). Stage 1 already has the real heights
  (SRTM) but uses them only to shade a flat sheet. The next step is to raise the ground itself so
  hills stand up and shift as the ship passes. Known problems to solve: the hills on stage 1 rise
  about 400 m (57 units), more than the ship's height above the ground (34), so heights must be
  compressed or the ship flown higher; roads, rivers, trees and buildings must all follow the
  surface; and shadows are flat shapes today. See `STAGE_MAPS.md` for what the stage has now.
  Tried first on the open-sea stages (2026-11-30, see `DECISIONS.md`), where only the islands rise.
- **Maps for the other planet stages**, made the way stage 1's was (`STAGE_MAPS.md`).
- **FSR 4** (owner, 2026-11-29: "consider later"). AMD's upscaler. Not checked yet: Godot 4.7 has
  FSR 1 and FSR 2.2 built in; FSR 4 usually reaches a game through the driver upgrading an FSR 3.1
  integration and needs a Radeon RX 9000 card, so it would probably mean adding FSR 3.1 ourselves
  (an engine module or extension). First step is to check what Godot supports at that time. The
  game does not need upscaling for speed (about 390 fps at 3440x1440 with 150% scale and 8x MSAA);
  the reason to do it would be image quality or as an option for weaker machines.
- **Night lights** on the dark side of the planet (`planet_night` is already supported).
- **Models, next round:** every ship and enemy has a real model since 2026-12-06 (built by
  scripts, see `MODDING.md`). Still plain: nothing on them moves (turrets do not turn, legs and
  wings are still), and they have no textures of their own beyond the shared hull surface.
- Buildings, ground textures and the ground hazards (fire, acid) still use the plain look.
- Replaying cleared stages pays full credits; a perfect campaign pays about 157,000.
