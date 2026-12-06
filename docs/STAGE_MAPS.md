# How stage 1's ground was made

Frontier stage 1, "Domžale Approach", is the first stage whose ground is a real place instead of
endless rule-made scenery. This is the record of what was done, in the order it was done, so the
same can be repeated for another stage. The reasons behind each choice are in `DECISIONS.md`;
the file formats are in `MODDING.md`.

## The place

The A1 motorway north-east from Dragomelj, Slovenia, past Domžale and into the hills. One game
unit is 7 metres, so the strip is about 1 km wide and 22 km long (144 by 3,200 units).

A stage is a straight strip but the motorway bends, so the corridor is "unrolled": the tool
follows the motorway, smooths that path heavily, and uses it as the strip's centre line. Distance
along the line becomes distance flown, distance to either side becomes position across.

## To rebuild it

    python tools\osm_to_map.py frontier1

Downloads are kept in `build\osm_cache\` and reused, so a second run needs no network. The tool
writes everything named `data\levels\frontier\level_01_map*`. A recipe at the top of
`tools\osm_to_map.py` names the place; a new stage needs a new recipe (motorway reference, start
point, rough heading, scale) and `"map": "<name>"` in the level's `background`.

## What is on the map, and where it came from

| Layer | Source | In the game |
|---|---|---|
| Roads, bridges | OpenStreetMap | Motorway, marked streets, unmarked lanes. Real bridges are drawn raised with railings and a shadow. Roads are wider than life. |
| Rivers, lakes | OpenStreetMap | Water with ripples from the wave map; shallows and banks. |
| Woods, farmland, built-up land | OpenStreetMap | Decide which ground texture is used where. |
| Meadows, orchards, quarries, car parks | OpenStreetMap | Mown grass, rows of small trees, bare rock, tarmac with bays and parked cars. |
| Hills | SRTM heights (NASA/USGS, about 30 m) | Shading only: slopes exaggerated five times light and darken the ground. The ground is still a flat sheet. |
| Ground colour | Sentinel-2 cloudless 2016 by EOX (10 m) | A tint over the game's own textures, so each field and wood has its real tone. Roads and roofs are filled in from the ground around them. |
| Trees | Placed by the game from the woods, orchard and built-up layers | Separate 3D trees, broadleaf and conifer, with shadows. Much larger than life. |
| Buildings | OpenStreetMap footprints (3,145) | Real place, outline and direction; walls, windows, shadow, pitched or flat roof. Houses up to 1.4 times life size, nudged off the wider roads. Roof colours and most heights are made up. |

The stage also ends with a climb-out (`"exit": "climb"` in the level file), because the next
stage is in orbit.

## Stage 5: London

    python tools\osm_to_map.py frontier5

Made the same way, with these differences (all are settings in the recipe):

- **Route by hand.** A list of places (`waypoints`) instead of a motorway: across the Greenwich
  Peninsula and the Isle of Dogs, then along the Thames from Limehouse to Kew. `lead_m` starts
  the stage 3 km before the first place, so the boss arrives at Westminster.
- **Scale 6 m per unit.** At 4.5 the river filled half the screen.
- **A city by default** (`default_built`): land with nothing mapped on it is built-up, and parks
  cut holes in it. No satellite tint and no hill shading: neither helps in a dense, flat city.
- **Fetched in pieces** (`pieces`): one request for all of central London times out on the public
  servers. Pieces are kept in `build\osm_cache\` and a failed run carries on where it stopped.
- **Baked at 3 pixels per unit** (`px`): a graphics card takes images up to 16,384 pixels long and
  this map is 4,600 units.
- **Building heights** from the `height` and `building:levels` tags where mapped. Above 9 units
  they are squeezed (`tall_from`, `tall_squeeze`, `height_cap`) to stay below the ships at 34.
- **Landmarks** (`landmarks`): found by name on the map, which gives the place, direction and
  size; mapped buildings there are left out and `game/scripts/view/landmarks.gd` builds a model.
  St Paul's is 90 m outside the strip and does not appear.

## Bloom: the Sava, and the growth

Bloom's ground stages follow the Sava from its source lake to the capital, a stretch each, with
more of the alien growth on every stretch. So far: stage 1, `bloom1`, Lake Bohinj to the gorge
(growth level 0.12); stage 2, `bloom2`, Bohinjska Bela, Lake Bled, Lesce, Radovljica and on to
Podnart (level 0.3, with `"towns": 0.6` so most sites start on built-up land; the island church
and Bled Castle are landmarks); stage 3, `bloom3`, Podnart, Kranj, Medvode and on towards Tacen
(level 0.5, 37% of the land); stage 5, `bloom5`, Medvode into Ljubljana and out east to the Sava
(level 0.85, 76% of the land; Ljubljana Castle and the cathedral dome are landmarks). Stage 4 is
inside the hive and has no map.

A recipe's `"growth": {"level": 0..1, "seed": n}` places the growth on the finished map. It
writes `<level>_map_growth.json` (sites and tendrils, for the 3D parts) and
`<level>_map_growth.png` (where the growth is, for the ground, trees and buildings). To place it
again without rebuilding the map, or to try another amount:

    python tools\osm_to_map.py bloom1 --growth
    python tools\osm_to_map.py bloom1 --growth 0.55

Level 0.12 gives 15 small separate sites on this map (3% of the land); 0.55 gives 43 large ones
that have merged, with 2,197 tendrils (45%).

## Pyre: the Aude, and the fire

Pyre's first three stages follow the Aude from its upper gorges to Carcassonne: `pyre1` (Usson,
Axat, Quillan), `pyre2` (Quillan to Limoux), `pyre3` (Limoux, Carcassonne and east; its walled
city is a landmark placed by hand with `at`, `toward` and `size_m`).

`"growth": {"kind": "fire", ...}` places rifts and lava flows instead of growth sites and
tendrils, in the same two files. Flows follow the map's real slopes (the relief image), so the
map needs one. `--growth [level]` redoes it alone, as for Bloom. Levels used: 0.12, 0.45, 0.6
(1%, 9% and 17% of the land is lava; the scorched land round it is far more). Where the stage's
look has a lava `water_color`, the map's rivers and lakes run with lava too.

## Licences

OpenStreetMap data is under the ODbL, the Sentinel-2 mosaic is CC BY 4.0, SRTM is public domain.
All are credited in `assets\CREDITS.md` and the README. Google and Bing maps must not be used.

## What was decided against, or left

- **Aerial photographs as the ground itself** (2026-11-29): no. Open sharp photos exist only
  country by country and differ in season, light and colour treatment, so stages would not match.
  A photo also has shadows, trees and roofs baked in, which would lie flat under the 3D ones and
  not line up with the widened roads. Made-up places (Bloom, Pyre, the ocean) could never have
  one. The tint from the worldwide satellite picture gives the real tones without those problems.
- **Railways**: supported by the tools, but there is none on this strip.
- **Crop rows along real field edges**: the map data has no outline for each field.
- **Real 3D hills**: to try later, see `DESIGN.md` section 8.
- **The other planet stages** still use the rule-made ground, boxes for buildings and painted woods.

## Real hills (trial)
`python tools/osm_to_map.py all --hills` (or one recipe name) makes `_hills.png` for maps that are
already built. See the 2026-12-06 entry in DECISIONS.md for how the heights are squeezed.
