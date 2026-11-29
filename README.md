# purge

An original top-down vertical scrolling shooter. Fly with the mouse, fire two weapons
with the mouse buttons, shift reactor power between shields and weapons with the wheel,
and spend credits on a branching tech tree between stages.

Built with **Godot 4.7.2** (standard build, GDScript). Windows x64.

## Run, build, test

```powershell
.\tools\run.ps1              # play from source (borderless fullscreen)
.\tools\run.ps1 --windowed   # play in a window
.\tools\build.ps1            # export build\purge.exe with the data, assets and mods folders beside it
.\tools\test.ps1             # headless rule tests
.\tools\validate.ps1         # check all data files against their schemas
.\tools\run.ps1 --bench      # stress benchmark, prints a BENCH line
.\tools\shot.ps1 -Out x.png -Delay 20 --demo --level=frontier/5   # screenshot without a window in front of you
.\tools\render_music.ps1     # re-compose the placeholder music files
.\tools\balance.ps1          # balance report: weapon dps, stage health and pay, prices
.\tools\example_mod.ps1 -Check   # install the example mod, validate, fly its stage, remove it
```

The scripts expect Godot at `H:\temp\godot\Godot_v4.7.2-stable_win64_console.exe`; pass `-Godot <path>`
to use another copy. `--set=key=value` overrides one setting for a single run (for example
`--set=fps_cap=240`); `-Driver vulkan` on `run.ps1` switches the renderer.

The game opens on the main menu: start a campaign (15 stages over three level sets: Frontier,
Bloom, Pyre) or a single set, buy and fit tech in the shop, then launch the stage. In a stage:
mouse to fly, LMB and RMB fire, wheel shifts power, middle button fires the special, Esc pauses,
F3 shows performance. Every one of those can be rebound under Options, Controls. Options also has
quality presets, a framerate cap, a colour-blind palette and background brightness. Debug builds (`tools\run.ps1`) also
have F4 stress test, F5 invincible, F6 reload data, PgUp/PgDn change level, and F7 in the shop for
credits. Saves are in `%APPDATA%\Godot\app_userdata\purge\saves`.

Useful switches: `--level=frontier/1` (straight into a level), `--loadout=weapon.laser.t4,special.seeker.t1`
(with --level, fit any items), `--flow-test` (plays the campaign by itself and prints each step).

## Layout

| Folder | Contents |
|---|---|
| `game/` | Godot project (scenes, scripts, shaders) |
| `data/` | All gameplay data as JSON (tech, enemies, levels, economy) |
| `assets/` | Models, textures, audio (Git LFS) and `CREDITS.md` |
| `mods/` | Local overrides for data and assets |
| `examples/example_mod/` | A complete mod: new weapon family, enemy, level set and music, no code |
| `tools/` | Run, build, test, validate, balance and screenshot scripts |
| `game/tests/` | Automated tests |
| `docs/` | `DESIGN.md`, `DECISIONS.md`, `MODDING.md` |

## Performance

Target: 240 fps at 3440x1440. Measured on a Radeon RX 9070 with the stress scene (about 1,000
bullets and 76 enemies): 819 fps average, 420 fps for the slowest 1% of frames, 0.02% of frames
over 4.6 ms. Real stages run at about 1,200 fps. Run `tools\run.ps1 --bench` to measure your own.

## Documents

- [Design](docs/DESIGN.md)
- [Decisions](docs/DECISIONS.md)
- [Modding](docs/MODDING.md)
- [Changelog](CHANGELOG.md)
- [Original build brief](GAME_BUILD_INSTRUCTIONS.md)

## Credits

Stage maps contain map data (c) OpenStreetMap contributors (ODbL). Planet images are from NASA.
Stage 1's ground colour: EOxCloudless https://cloudless.eox.at by EOX IT Services GmbH (Contains
modified Copernicus Sentinel data 2016), CC BY 4.0.
Ground textures are from ambientCG (CC0). Full list: `assets/CREDITS.md`.

## License

GPL-3.0, see `LICENSE`.
