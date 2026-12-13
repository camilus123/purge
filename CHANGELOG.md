# Changelog

## Faster endless rounds, high scores, crash on quit (2026-12-13)
- Fixed: the game crashed while closing, which made Windows hold it for several seconds to
  write a crash report. The model templates added on 6 December were never freed. Closing
  takes about a tenth of a second again.
- Endless mode: each round runs 10 percent faster than the last (waves, enemies and their
  shots; your own ship and weapons keep their speed), up to 2.5 times.
- Endless mode: the ten best runs are kept as a high score list with score, round, kills,
  time and date. "Endless mode" in the menu now opens a page with the list and a Start
  button, and the end of a run says where it placed.

## Endless mode (2026-12-13)
- "Endless mode" is in the main menu. It is flown with the ship of your newest save, repaired
  and with full special ammunition, or with a basic ship if there is no save yet.
- Waves of all three factions come round and round: 38 seconds each of Frontier, Bloom and
  Pyre. Each round the enemies have 30 percent more health and hit 12 percent harder.
- The run ends when the ship is lost. A summary shows the round reached, kills, time and
  score; the best score is kept and shown under the menu button.
- Nothing from an endless run touches the save: no credits, no damage, no spent ammunition.
- This replaces the debug-only test range.

## Smooth water edges (2026-12-12)
- River banks, quays, lake and sea shores and the edges of lava rivers ran in small steps, most
  plainly along the Thames. They are smooth now on every stage that has a map.

## Colour-blind palette measured (2026-12-12)
- The palette had never been checked. Measured now for red-weak, green-weak and blue-weak
  sight (`tools/palette_check.py`), it had three weak spots, all fixed:
  ground hazards were magenta, which red-green colour-blind eyes see as nearly the blue of
  your own shots (now red); the Pyre seeker was near white, like the Coil Rail's trace (now
  amber); and the ring round a Chorus Node was blue, your colour (now orange).
- The nearest pair of "yours" and "theirs" is now 20 apart on the usual scale of colour
  difference, where 2 is just noticeable. With the normal colours it is under 2.

## London's street lamps (2026-12-12)
- Frontier stage 5 flies over London at dusk, but only its windows were lit: the real streets
  were dark. Now about 3,900 lamps stand along them, each a soft pool of warm light at the
  kerb: both sides of streets and main roads, alternate sides of lanes.

## Fire and acid on hills (2026-12-12)
- A fire patch or acid pool that lands on a hill now stays on the spot where it landed. Before,
  it was carried along as if the ground were level, so on high ground it slid backwards over
  the hillside (by up to five units in its life on the highest hills).

## The hive's walls close in (2026-12-10)
- Bloom stage 4, "Living Hive", now does what its description says. From about 15 seconds in,
  walls of tissue come in from both sides until the way is half as wide as a normal stage, and
  they open again at the end. A glowing vein marks each wall's edge.
- The walls push the ship inward and do not hurt it. Shots from either side end at a wall,
  enemies stay between them, and waves written for the full width are drawn together to fit.
- Any level can have walls: see "walls" in docs/MODDING.md.
- Fixed the same day: after the stage was cleared the walls stood still while the floor went
  on flowing under them. They now move with the floor at all times.
- Fixed 2026-12-12: while flying, the foot of each wall slid along the floor (the walls moved
  a little slower than the floor they stand on). They now move at the floor's own speed.

## New or classic sound and music (2026-12-09)
- Two new choices under Settings, Audio: "Sound effects" and "Music", each New or Classic.
  Classic effects are the first simple tones (beams as a string of blips, one explosion for
  everything, and no sound for the things that had none: enemy fire, shield down and back,
  boss arrival, stage cleared). Classic music is the five short loops made in code, set to
  play as loud as the new tracks. Both switch at once, also in the middle of a stage.

## Real music (2026-12-09)
- Five recorded tracks replace the short loops made in code: "Synth Wave" (menu and shop) and
  "Space Synth Wave" (Frontier) by Alex McCulloch, "Alien World" (Bloom) by Tsorthan Grove,
  "Heavy Dungeon" (Pyre) and "Heavy Boss Battle 1" (bosses) by MintoDog. All are public
  domain (CC0) from OpenGameArt; see `assets/CREDITS.md`.
- All five play at the same loudness in the game. As downloaded they differed by up to 13 dB.
- The music dips for a moment under the stage-cleared jingle.

## Sound effects rebuilt (2026-12-06)
- Every sound effect is new. Each is built in layers (a hard start, a body, a tail) and most
  have three to five takes, one picked at random each time, so held fire no longer sounds
  like one sample repeating. 81 files in `assets/audio/sfx`, made by `toolsender_sfx.ps1`.
- Each weapon has its own voice: the pulse laser snaps, the scatter emitter fizzes, the chain
  gun knocks, the flak cannon thumps, the coil rail cracks and rings. The beams and the arc
  phaser are one held hum for as long as they fire, not a string of blips, and the coil rail
  whines upward while it charges.
- Explosions come in four sizes chosen by what blew up: a drone pops, a carrier booms, a boss
  goes down in a three-second chain of blasts.
- New sounds: enemy fire (a different one for the Frontier, the Bloom and the Pyre), the
  shield going down and coming back, a boss arriving, the stage cleared, the player's ship
  lost, and separate launches for each special weapon.
- Sounds are heard from where they happen: an explosion on the left is on the left.
- The game was very quiet and the music was louder than the effects. Effects are about 12 dB
  louder and the music 4 dB; a limiter keeps the sum from distorting when a lot happens at
  once. You may want to turn your speakers down a little the first time.
- After a first listen: the Lance and Sunlance beam is a smooth hum instead of a buzz; the Coil
  Rail's shot has no ringing tail; its charge is a soft low hum that rises, clicks once when
  full and then drops to a quiet murmur while held (it was a loud whine for as long as held).
- The music itself is not changed yet.

## Balance pass: weapons, missiles and the Pyre (2026-12-06)
- Phaser: about twice as strong at tier 1 and three times at tier 5 (damage 45/60/78/98/122 to
  95/135/195/275/390). It was the weakest gun by far and could not kill three of the six
  bosses in time.
- Chaingun: tiers 1 to 3 and tier 5 hit harder (5/6/7/7/8 a round to 6/7/10/7/9), so the step
  to tier 4 is no longer a jump of more than double.
- Autocannon: tiers 1 to 3 slightly up, tiers 4 and 5 down (22/28/34/42/52 a shell to
  24/31/41/29/38), for the same reason: tier 4 was 2.7 times tier 3.
- Laser beam (tiers 4 and 5): stronger and thirstier (195 and 280 to 285 and 400; energy 70 and
  95 to 85 and 110). The tier 4 beam was weaker than the tier 3 bolts it replaces.
- Seeker and swarm missiles do about a third more damage; they were far behind the others.
- The Pyre's armoured units resist kinetic and explosive hits by 45%, not 60%. Energy weapons
  are still the right tool there, but no longer the only one.
- New tool, `toolsalance_sim.ps1`: an automatic pilot plays the whole campaign with nothing
  drawn (about 90 seconds) and prints kills, damage taken, boss times and credits per stage.

## Clouds pass over buildings properly (2026-12-06)
- A cloud used to stop or smear at the edge of a large building: its roof took the cloud only
  from its corners. Buildings now look the cloud up for every pixel, as the ground does, with
  the same light and shade on it, so a cloud runs unbroken across streets and roofs.
- Landmarks (the dome, towers, bridges, the walled city) are under the clouds too; before,
  they stood out through them.

## Real models for every ship and enemy (2026-12-06)
- The player ship, all 33 enemies and boss parts and all six bosses are real models now, not
  shapes put together from boxes, balls and cones. Each keeps the size, colours and glowing
  marks of the shape it replaces, so hitboxes and the look of each faction are as before:
  Frontier ships have swept wings, armour plates, nozzles and gun barrels; the Bloom has
  lumpy bodies, legs, veins, membranes and jaws; the Pyre has curved horns, cages, stacks and
  toothed drums.
- Bosses carry their parts where they did: gun platforms, egg cups, tendril sockets, brazier
  wells and horn seats sit under the parts that mount on them.
- The models are written as scripts and built by Blender (`tools\models.ps1`), so a shape can
  be changed by editing a few numbers and building again. `tools\model_sheet.ps1` pictures
  any set of models side by side.
- In `data/assets.json` a model entry can take `"surface"` (`player`, `plated`, `tissue` or
  `forged`) to get the game's own hull surface on a `.glb` file.

## Raised ground no longer flickers (2026-12-06)
- On every stage with raised ground except the Aude ones (islands, the Bloom stages, the hive,
  the rift, the Throne World, and stage 1 since it got hills) the ground near steep slopes
  jumped a little every few frames, which showed as trees, buildings, growth and lava edges
  flickering. Fixed.

## Real hills on every stage with a real map (2026-12-06)
- Stages 1, 6, 7, 8, 10, 12 and 13 raise their ground from real heights as stage 11 does.
  Gentle country stands lower than the gorge: the tallest ground is 22 units on stages 6 and
  11, 10 to 18 elsewhere.
- Lakes and rivers lie level: the ground comes down to the water over a dozen units.
- Landmarks stand on the hills.
- The option is now "Real hills (from the next stage start)". London (stage 5) has no height
  data and stays flat.

## Real hills, as a trial on stage 11 (2026-12-06)
- The first Aude stage raises its ground into the real hills of the gorge: the valley floor
  stays level under the ships and the slopes stand up to 22 units above it. Trees, buildings,
  fire fountains and the shadows of ships, trees and buildings follow the ground.
- New video option "Real hills (trial, stage 11; from the next stage start)", on by default,
  off on the Low preset. Only stage 11 has hills so far.

## Through the Rift, and better lava everywhere (2026-12-05)
- Molten lava is redrawn for every stage that has it: where it cools, the crust breaks into
  plates, each its own shade, with bright cracks between them that drift and fold slowly; open
  lava glows orange to white-hot between the plates.
- Pyre's fourth stage is the inside of the rift now, not the hive's floor in red. There is no
  ground, only a sea of lava with hotter and cooler reaches and whirlpools turning in it.
- Slabs of black crust float on the sea, raised, cratered and cracked, hot along the rim, with
  clusters of obsidian spikes on them.
- The rift's walls stand up along both edges (real raised rock, as the islands are) with needles
  of rock leaning out and streams of lava running down into the sea.
- Fountains of fire out in the open lava, streaks of sparks, and the heat shimmer over everything.

## The Throne World's rock is cratered (2026-12-05)
- Its bare ground has craters with raised rims at three sizes, boulders and cracks, shaded by
  the sun the way the asteroids' surface is. A few of the largest craters glow dull red.

## The Throne World (2026-12-05)
- Pyre's last stage is a world of its own now, not a burnt city of ordinary blocks. Black rock
  stands up out of a sea of lava: real raised terrain, as the islands are, with crags and paler
  ash on the high ground.
- The low ground is lava: lakes and winding rivers of it, with fire along stretches of the
  shore, glowing fissures in the rock beside it, sparks on the wind and the heat shimmer.
- Its buildings are its own: black towers with slits of fire, a ring of teeth round a burning
  crown and two horns; stepped altars with a molten pool on top and a spike at each corner;
  clusters of obsidian spikes. They gather into strongholds with wasteland between, and bare
  rock needles stand everywhere.
- The ring of scorched ground round a landed fire patch is charred, not purple.

## Heat shimmer on trees and buildings, with a setting (2026-12-05)
- The shimmer over molten lava now wavers the trees and buildings standing there as well as the
  ground, all together. Ships and shots are not affected.
- New video option "Heat shimmer over lava" (on by default; off on the Low preset). It can be
  switched during a stage.

## Pyre's fire, second try (2026-12-05)
- The single flames dotted along every rift and lava flow are gone: from above they were
  bobbing yellow balls. About four rifts in ten keep a dense fountain of fire at their heart.
- Fire is now drawn where the lava meets the land: ragged tongues of flame that lick out along
  stretches of the edge and die back, patches of scorched ground still burning further out, and
  sparks carried on the wind.
- Heat shimmer: the ground on and beside molten lava wavers, as seen through hot air.

## Pyre on the Aude, with rifts, lava and fire on the map (2026-12-04)
- Pyre's first three stages follow the Aude in the south of France. "The First Rift": the upper
  gorges past Axat to Quillan. "Burning Continents": Quillan, Esperaza, Couiza, Alet and Limoux.
  "Iron Citadel": on to Carcassonne, whose walled city (two rings of wall, towers under slate
  roofs, the castle and the gate) is the citadel; the Gatekeeper arrives there.
- Fire is placed on the map as the growth is for Bloom. Rifts are long cracks full of molten
  lava: dark slabs of crust drifting on it, glowing cracks between them, a cooled rim, its light
  on the ground beside it. Lava flows run from the rifts downhill by the real slopes.
- Round them the land is scorched black with embers in it, trees are charred and some are alight,
  buildings are burnt out, and flames stand along the rifts.
- On the second and third stages the Aude itself runs with lava.

## Both branches of armor and reactor can be owned (2026-12-02)
- Buying Heavy armor no longer locks out Reactive, and a Steady reactor no longer locks out
  Surge. As with weapons, shields and specials, you can buy any of them, keep them all and fit
  the one you want for the next stage. Buying into a second branch does not change what is fitted.

## Clouds over the growth; acid pools that land (2026-12-02)
- Fixed: pods, tendrils and real buildings showed through the cloud layer (it is painted on the
  ground and they stand above it). They are now hidden by a cloud over them, as trees already were.
- Acid pools (and Pyre's fire) behave as their description says. They were blobs that flew on
  across the screen and off it. Now a pool is lobbed at where the ship is, lands there, lies on
  the ground and is carried down the screen with it. Where it lies it eats a scar of dark tissue
  into the ground round it, so it belongs to the growth. Its size and damage are unchanged.

## Bloom's last stage over Ljubljana (2026-12-02)
- "Heart of the Swarm" ends the Sava: Medvode, Tacen, Sentvid and Siska into Ljubljana, round
  the castle hill on the Ljubljanica's bend, and out east to where the river meets the Sava.
  31 km, 13,263 real buildings. The Root Mind arrives over the centre.
- The world is lost: 97 growth sites have merged into one mass over 76% of the land, with 5,480
  tendrils through the streets. Ljubljana Castle and the cathedral's dome are landmarks.
- To keep the frame rate, tendrils branch once instead of twice where the growth has nearly
  everything, and its smaller skin marks are left out on this stage.

## Inside the hive, brought up to the new growth (2026-12-01)
- Bloom stage 4, "Living Hive", was a flat painted floor. Its floor is now raised: narrow ribs
  across the way, slow swells, and paler walls of stretched tissue standing up along both edges.
- It has the blistered, pored, wrinkled skin of the growth outside, lit by its real slopes.
- Clusters of pods stand on the floor and the walls, each sending out tendrils, and long cords
  run the length of the passage. They are made for the hive itself, which has no map.
- The ships' shadows lie over the raised floor.
- Fixed: the ships' shadows kept the previous stage's ground shape (a map's growth mounds) when
  the next stage had none.

## Bloom stage 3 over Kranj (2026-12-01)
- "Spore Storm" continues down the Sava: Podnart, Kranj with its old town on the rock between
  the Sava and the Kokra, the reservoirs at Trboje and Zbilje, Medvode and on towards Tacen.
  28 km, 5,663 real buildings. The Brood Mother arrives over the reservoirs.
- The growth has 37% of the land: 62 sites merged into masses and 2,918 tendrils.
- Kranj's parish church is a landmark, placed by hand (a church of the same name further down
  the valley was found by the name search instead).

## Bloom stage 2 over Bled and Radovljica (2026-12-01)
- "Spreading Rot" continues down the Sava from where stage 1 ends: out of the gorge at Bohinjska
  Bela, over Lake Bled, then Lesce, Radovljica and the valley beyond, with 4,640 real buildings.
- Lake Bled has its island, with the church, its bell tower and the steps as a model, and Bled
  Castle stands on its rock above the shore.
- More growth than stage 1: 33 larger sites, most of them started in the towns, 481 tendrils
  running along the streets, 13% of the land.
- Map tool: islands in a lake are cut out of the water (they were drawn as lake); a landmark can
  be given a place by hand in case the map does not have its name; growth sites can be made to
  favour built-up land.

## A rougher skin for the growth (2026-12-01)
- The growth is no longer smooth. Pods and tendrils have blisters, pores with swollen lips and
  fine wrinkles that the sun picks out, and a wet highlight, done the way the asteroids' small
  craters are. The tissue lying on the ground has the same, on every Bloom stage.
- Large pods are rounder (they showed their seven sides).

## The Sava for Bloom, and growth that is part of the world (2026-12-01)
- Bloom's first stage, "First Contact", now flies over Lake Bohinj and down the Sava Bohinjka
  valley (Slovenia): the lake, the river, real woods, hills, fields and 959 buildings.
- The alien growth is no longer flat patches of noise. On a map it is placed: sites of tissue
  that bulge up out of the ground with pods crowding them, and 3D tendrils that run out from each
  site, creep along roads and keep out of the water, with a pulse of light running along them.
  Buildings and trees it reaches turn dark and overgrown and stand on its mounds; the land round
  it turns sickly; the ships' shadows lie over the mounds.
- How much growth there is comes from one number per map, so each later stage can have more
  sites, bigger ones that merge, and longer tendrils. Stage 6 has the least: 15 small sites.
- Fixed in the map tool: a large lake mapped as several pieces of shore was filled piece by
  piece and came out with straight-cut edges.

## London for stage 5 (2026-11-30)
- "Fleet Blockade" now flies over London at dusk, from the Royal Docks in the east up the Thames
  to the west: 28 km of real roads, bridges, docks, parks and 14,334 real building outlines from
  OpenStreetMap, at 6 metres to a unit. Windows are lit.
- Landmarks have their own models, placed where the real ones stand: the O2, One Canada Square,
  the White Tower, Tower Bridge, the Shard, the London Eye (it turns), the Elizabeth Tower (Big
  Ben) and Battersea Power Station. The boss arrives as the Eye and Westminster come into view.
- Tall buildings are squeezed so that none reaches the height the ships fly at.
- The map tool can follow a route given as a list of places, fetch a city a stretch at a time,
  treat unmapped land as built-up, find landmarks by name and bake long maps a little coarser.

## Raised islands (2026-11-30)
- On the open-sea stage (Frontier 4) the islands are real hills: the ground is a mesh
  pushed up from the same shape that draws the beach, grass, woods and rock, so the high ground
  leans and slides against the coast as the ship passes. The sea stays level.
- The islands' woods are 3D trees standing on the slopes.
- The shadows of the ship and the enemies are laid over the hills.
- Clouds stay level: hills pass under them, and a tree under a cloud is hidden by it.
- With "Buildings, trees and clouds" off the islands are flat as before.

## Cratered asteroids (2026-11-29)
- Each asteroid has a few large impact craters in its actual shape, deeper than before and with
  a raised rim, so they show on its outline and catch the sun and the ambient shading.
- The surface is drawn with many small craters of mixed sizes (a dark bowl, a rim lit on the
  sunny side and shaded on the other) and fine pitting. These do not depend on the Shadows
  setting.

## Real building outlines (2026-11-29)
- Stage 1's buildings are the real ones: 3,145 footprints from OpenStreetMap, each in its real
  place, shape and direction, with walls, windows, a shadow and a roof. Houses have pitched tile
  roofs (a real ridge on plain four-cornered ones), halls and blocks of flats have flat roofs.
  The stand-in boxes are gone from this stage.
- Houses are drawn up to 1.4 times life size so they are not specks; large buildings keep their
  size. The game's roads are wider than the real ones, so 786 buildings beside a road are nudged
  off it and 21 that could not be are left out.
- Trees keep off the buildings, and the made-up grid of garden plots is no longer drawn.

## Trees are trees (2026-11-29)
- On a stage with a map, woods are made of separate 3D trees: broadleaf crowns and stands of
  conifers, each with its own size, shade of green and shadow. They lean with the view as you fly
  over, like the buildings. Their colour follows the satellite picture, as the ground's does.
- Orchards are rows of small trees, gardens have a tree here and there, and the odd lone tree
  stands in open grass. No tree stands on a road, in water or on a car park.
- The ground under a wood is now its shaded floor instead of a picture of treetops.
- Trees are part of "Buildings, trees and clouds" in the video options and go when that is off. Stages without a
  map (all but stage 1) are unchanged.

## Car parks: real shapes, smaller cars (2026-11-29)
- Car park outlines keep their corners. They were being thinned like the outline of a wood, which
  turned small lots into ragged wedges.
- Parked cars are about half the size and there are many more of them: two rows of bays back to
  back with an aisle between, most bays taken, in white, silver, black, red and blue.

## Real ground colour and more kinds of ground (2026-11-29)
- Stage 1's grass, fields and woods take their colour from a satellite picture of the same place
  (Sentinel-2 cloudless 2016 by EOX), so fields differ from one another the way the real ones do
  and woods and meadows have their real tones. The picture only tints the ground; the detail still
  comes from the game's own textures, and roads and roofs in the picture are filled in from the
  ground around them so they leave no ghost marks.
- New kinds of ground from the map data: meadows (mown grass), orchards (rows of trees), quarries
  and bare ground, and car parks and paved yards. Scrub counts as woods.
- The made-up field grid is off where the real colour is used.

## Climb-out: a hard pull to vertical (2026-11-29)
- At the end of stage 1 the ship now pitches up through almost a right angle in the first half of
  the climb, flame streaming behind it, until it is seen from the front; then it comes straight
  towards the camera and the view whites out. Once it stands on its tail the flame is behind the
  hull, so only a glow round the ship shows.

## Climb-out: visible pitch and a growing flame (2026-11-29)
- The engine flame used to grow underneath the ship, where it could not be seen. It now trails
  behind the engines and grows to several ship lengths, with a glare at the nozzles and fire and
  smoke streaming back.
- The nose pitches up further, and the white-out starts later so the climb is not hidden by it.

## Real hills and a climb-out (2026-11-29)
- Stage 1's ground is shaded by the real terrain (SRTM heights, 278 to 681 m along the route):
  the flat plain at the start and the hills the motorway climbs into further on. The made-up
  rolling hills are switched off on a map that has real ones.
- A level can end with `"exit": "climb"`. Stage 1 does: once the stage is cleared the controls
  lock, the ship lines up, pitches its nose up and accelerates away while the ground streams
  past, and the view whites out into the results. The next stage is in orbit.

## Bridges that look like bridges; river water (2026-11-29)
- A bridge no longer has a ring round it. The road carries straight across; there is a concrete
  edge and a railing along each side only, the ends are square, and the shadow falls to one side.
- River water on a map uses the wave map at a small scale, so ripples look right whichever way
  the river runs (the old ripples only suited a river flowing up the screen), and its colour is a
  river's: green over the shallows, dark in the channel.

## Real bridges, railway support, "Domžale Approach" (2026-11-29)
- Stage 1 is now called "Domžale Approach".
- Bridges come from the map data and are drawn above whatever they cross, with a deck, parapets
  and a shadow: the motorway over local roads and rivers, and local roads over the motorway. What
  passes underneath is no longer drawn as a junction. A wide river under a road still gets a
  bridge even where the data does not mark one; a narrow stream runs through a pipe under the road.
- Railways can be drawn (a stone bed, sleepers and two rails). None lies within stage 1's strip.
- Roads and railways in tunnels are left out.

## A stage always starts at the start of its map (2026-11-29)
- The ground's position was never reset: it kept counting through the menus and from one stage
  to the next. On endless ground nobody could tell, but on a map it meant a stage began somewhere
  different each time, and after a few replays beyond the end of the map. Starting or restarting
  a stage now puts the ground back at its start.
- Past either end of a map the rule-made ground takes over instead of the last row being smeared.

## Stage 1 over a real place (2026-11-29)
- Stage 1's map is now made from OpenStreetMap data: the A1 motorway corridor north-east of
  Dragomelj in Slovenia, about 22 km of it. The motorway with its real interchanges, main and
  minor roads, the rivers and streams, lakes, villages, woods and farmland are all where they are
  on the map. Buildings are stand-ins placed in the built-up areas.
- `tools/osm_to_map.py` follows a motorway, smooths its path into the centre line of the stage
  and unrolls everything near it into a straight strip. A recipe names the place.
- Minor roads are drawn as narrow tarmac with a grass verge instead of a flat grey strip, and
  streams have a thin muddy edge instead of a sandy beach.

## Designed maps (2026-11-29)
- A stage can now fly over a map that was laid out as a whole instead of ground made by rules.
  Stage 1, "Coastal Approach", has the first one: in from the sea over a harbour town, up a river
  valley of farms and woods with a highway and country lanes, through a market town on the river,
  to a city at the end.
- On a map, roads are lines with a kind and a width: they curve, keep their width through
  junctions, have rounded corners and centre lines that stop at junctions, and any road that
  crosses water is a bridge. Towns are whole blocks with streets round them.
- `tools/make_map.py` makes a map from a layout file (`<level>_map.json`) that can be edited by
  hand. Stages without a map, and the endless test range, use the rules as before.

## Roads (2026-11-29)
- Highways are straight and lie on the same grid as city streets, so inside a city a highway is
  its main avenue and every side street meets it squarely instead of being cut across.
- Two highways meet at a roundabout with a planted island.
- Country lanes run across the fields on some grid lines, so streets leaving a city carry on
  instead of stopping at the last block; lanes cross the river on small bridges.
- Centre lines stop at junctions.

## Ocean, city edges, shimmer and boss explosions (2026-11-29)
- Bosses no longer vanish in one small explosion. The wreck stays, lists and sinks while
  explosions walk across it for two and a half seconds, then goes up in one large blast with
  shock rings. Every enemy shot in the air disappears when a boss dies.
- The sea is drawn from a seamless wave map (`assets/textures/waves.png`, generated by
  `tools/make_wave_map.py`) at three sizes drifting with the wind: its own colour in the troughs,
  sky on the slopes, brighter backs towards the sun, a little foam on steep crests.
- Cities are made of whole blocks and end at a street. Outer blocks are suburbs: houses with
  coloured roofs in gardens divided into plots; only the centre is paved and tall.
- Ground detail no longer shimmers when scrolling: relief shading is taken from the broad layer
  of each texture only, and the fine layer uses a slightly steadier mip level.
- A moving acid or fire blob animates smoothly (its pattern used to change in steps as it moved).

## Ground relief and detail (2026-11-29)
- The ground is shaded by its own shape: hills, tree canopy, hedges and ploughed rows, river
  banks, island hills, lava rock and the grain of each texture catch the sun or fall in shade.
  Woods throw a shadow on the grass beside them.
- Cities: every building throws a shadow on the ground; streets have pavements with kerbs and lane
  markings; at dusk the street lamps are lit.
- Islands: the sea bed shows through the shallows (rippled sand, weed, moving lines of light);
  foam is a soft breathing band; sandbanks no longer get a white ring.
- Open sea: a smooth swell with faint wind ripples. The white specks and blocky patches are gone
  (they came from the noise used for shading; shading now uses a smoother noise).
- Clouds use the smoother noise too, and their shadows are soft.

## Shipyard, islands, ocean and clouds (2026-11-29)
- The shipyard is built of real structures: lattice girders with bracing and lights, pressurised
  modules with windows, solar wings, a dry dock holding a half-plated ship, and fuel tanks.
- Islands have no roads, fields or rivers. They have beaches with a wet strip, grass and woods,
  and bare rock on high ground.
- The sea has a moving swell, turquoise shallows over sand, deep blue further out, light on the
  crests and surf rolling in on the beaches.
- Clouds have ragged, wispy edges, are lit from one side and throw shadows on the ground.
- Hulls have surface relief: plates stand proud of their seams and catch the light (a bump effect
  worked out in the shader, no texture needed).

## River, water and asteroid fixes (2026-11-29)
- The river now runs through cities between stone quays instead of vanishing under them. Every
  highway and about one city street in three crosses it on a bridge; no buildings stand in it.
- Water has depth (dark mid-stream, pale shallows), long ripples carried downstream, soft light on
  the crests and foam at the banks.
- Asteroids no longer pass through the planet (they stay above its surface).
- Asteroid shapes are rounder: broad lumps with a few flattened faces and shallow craters.

## Ground textures (2026-11-29)
- The ground takes its detail from photo textures (grass, soil, tree canopy, sand, concrete,
  asphalt, rock, lava crust, lava; CC0 from ambientCG), mixed at two sizes so the tiling does not
  show. The colours stay those of each stage. Rivers have ripples, glints and shallows; Pyre's
  rivers are flowing lava and its dead ground is cracked lava rock.
- Asteroids use a rock texture and have about three times as many polygons.
- Turning "Buildings and clouds" off also turns the ground textures off.

## Buildings, asteroids and ground hazards (2026-11-29)
- Buildings have roofs with a parapet, machinery and helipads, rows of windows (some lit, many
  at dusk), and taller ones are towers on a podium or step in near the top. Pyre's are burnt out
  with ember-lit windows; Bloom's have growth creeping up the walls.
- Asteroids are five different craggy rocks with craters, each tumbling about its own axis.
- Acid and fire pools are churning surfaces with a ragged bright edge instead of flat discs.

## Sharper clouds (2026-11-29)
- The planet's cloud layer is now an 8192x4096 map (Solar System Scope, CC BY 4.0, via Wikimedia
  Commons). `planet_cloud_threshold` in a level's background sets how much thin haze is dropped.

## Sharper Earth (2026-11-29)
- The planet's surface map is now 8192x4096 (from NASA's 21600x10800 original), about one image
  pixel per screen pixel at 1440p with 150% render scale.
- `docs/DESIGN.md` has a "To consider later" list, starting with a planet in more stages.

## Earth from orbit (2026-11-29)
- The two orbit stages show NASA's Blue Marble map of Earth with a real cloud layer drifting over
  it (credits in `assets/CREDITS.md`).

## Planet from a photograph (2026-11-29)
- Orbit stages can wrap a 2:1 world-map image round the planet (`planet_texture` in the level's
  background, a `textures` entry in the asset manifest), with optional cloud and night-light maps.
  Without the image the planet is painted as before.

## Visual pass 1: materials, lighting, explosions (2026-11-29)
- The built-in models have surface detail worked out from their shape, with no textures: plated
  hulls with panel seams, scuffed paint and hatches (Frontier and the player), wet veined tissue
  (Bloom), and rusted iron with heat glowing in the seams (Pyre). A rim light picks out silhouettes.
- Metal reflects a sky; a second light is coloured by the backdrop (lava glow from below in Pyre,
  green in Bloom, cool blue elsewhere); ships shade themselves, with ambient occlusion.
- Soft shadows on the ground under the ship and every enemy on planet stages.
- Explosions are a flash, a shock ring, balls of fire and drifting smoke as well as sparks.
- The player's engines have flames that lengthen under thrust.
- New option: Shadows (Video tab; off in the Low preset).

## Milestone 8: Polish and performance (2026-11-29)
- Options are on four tabs (Controls, Video, Audio, Accessibility), in the main menu and the
  pause menu.
- Every game input can be rebound to a key or a mouse button; taking another action's button
  swaps the two; Esc always pauses. The HUD and the shop show the bound keys.
- Quality presets (Low, Medium, High), window mode, render scale, anti-aliasing, glow,
  buildings and clouds on or off, and how many sparks are drawn.
- Colour-blind palette (blue for your shots, orange for theirs, magenta for ground hazards; blue
  and orange instead of green and red in the shop) and a background brightness slider.
- `tools\balance.ps1`: a balance report from the data files.
- `examples/example_mod/` and `tools\example_mod.ps1`: a mod that adds a weapon family, an enemy,
  a level set and a music track without code, with a check that installs, validates and flies it.
- The validator checks extra tech and enemy files from mods instead of only indexing them.
- Beam lasers (Lance, tiers 4 and 5) were weaker than the tier below them; damage raised 50% and 40%.
- Fixed: starting the game with any command-line switch (such as `--verbose`) stopped the settings
  from being saved. Only switches that change settings, and test runs, do that now.
- A save that names a level set which no longer exists (a removed mod) drops that set.

## Old campaign saves reach Pyre (2026-11-28)
- A campaign saved before Pyre existed kept its two-set stage list, so it ended after Bloom.
  Loading such a save now adds the missing sets; a finished one opens on the first new stage.

## Milestone 7: Set 3 "Pyre" (2026-11-28)
- Third level set, five stages: The First Rift, Burning Continents, Iron Citadel (mini-boss:
  The Gatekeeper), Through the Rift, The Throne World (final boss: The Furnace King). The campaign
  is now 15 stages from start to end.
- 13 Pyre enemies. Heavy units resist 60% of kinetic and explosive damage, so energy weapons and
  rails matter. Rift Callers keep summoning Imps, War-Engines and Hulks leave fire on the ground.
- New data features: `homing` on enemy attacks, `armor_pierce` on weapons (Coil Rail: 75%).
- Burning-world backdrops (themes `pyre_edge`, `pyre`, `pyre_citadel`, `hellscape`, `pyre_throne`)
  and a Pyre music loop.
- Fixed: ground noise broke into stripes far from the map origin.

## Saves that cannot be silently off (2026-11-28)
- Starting the game with any command-line switch (for example `--windowed`) used to switch off
  saving of the run as well as of the settings. Now only automated test runs skip saving.
- The shop shows when and where the run was last saved, or why it was not; the Continue button
  shows which save it opens; every save is written to the log, and 30 log files are kept.
- Automated test runs no longer mark level sets as completed in the player's profile.

## Saving and rear turrets (2026-11-28)
- The run is saved after every purchase, sale, fitting, repair, restock and stage pick, when a stage
  is cleared (before the results screen), and on quitting by any route.
- Shots on their way to a boss's turret pass over the hull in front of it, so rear turrets can be
  hit by every weapon, not only by piercing ones. Beams hit the turret instead of the hull under it.

## Saves, replay and weapon slots (2026-11-28)
- A finished run stays saved. It can be loaded or continued, and the shop has a stage picker for
  replaying any stage reached so far with the current ship and equipment.
- One owned weapon can be fitted to both weapon slots.
- "Low power" on the HUD cleared only when the weapon next fired; it now clears as soon as the
  energy pool can pay for a shot.

## Milestone 6: Set 2 "Bloom" complete (2026-11-28)
- Five stages over increasingly infested worlds, ending inside the living hive and at its heart.
- Twelve swarm enemies: Skitters in large numbers, Flits, acid-lobbing Bile Throwers, armored
  Carapaces, Blister Pods that burst into Skitters, regenerating Sinew Walls, Chorus Nodes that
  drive their neighbours, the Brood Mother mini-boss and The Root Mind boss.
- New abilities, all in data: regeneration, spawn-on-death, attack-rate auras, lingering acid pools.
- Infested ground (creep with pulsing veins over the same towns and fields), spore clouds, a hive
  interior, organic placeholder models, acid bullet sprites and a Bloom music track.
- Long stage names fit the HUD; large enemies flash more gently when hit.

## Feedback after Milestone 5 (2026-11-28)
- Boss turrets no longer slip under the wings: turrets are carried around the boss's roll axis, so they stay fixed to the hull while it banks.
- Chain Gun tiers I to III never overheated (they cooled faster than they heated). Every tier now
  overheats after about 6 to 7 seconds of continuous fire.
- Pickups are tiles with a symbol (diamond for credits, cross for repair, shield, shell for ammo)
  instead of glowing blobs; enemy mines are red.
- Enemies can have several hit circles (`hitboxes` in the enemy data), so the wings, pylons and arms
  of large enemies and bosses can be hit.

## Milestone 5: Set 1 "Frontier" complete (2026-11-28)
- Five stages: Coastal Approach, Asteroid Belt, Shipyard, Ocean Descent, Fleet Blockade.
- Mini-boss (Bastion Platform, four turrets, two phases) and boss (Dreadnought Halberd, six
  destructible batteries, three phases, launches fighters), with a boss health bar.
- New enemies: Lancer, Sower (mine-layer), Flak Turret, Aegis Tender (shield projector), Hangar
  Carrier, plus the boss parts. 14 Frontier enemy types in total.
- Pickups (credits, repair, shield, ammo), damage numbers, low-armor alarm, boss phase effects.
- Backdrops per stage: asteroid field, shipyard girders, open ocean with a cloud deck, city at dusk.
- Placeholder music for menus, stages and bosses, with a music volume slider.
- Off-screen screenshot tool and a watchdog that closes stuck automated runs.

## Coil Rail and river (2026-11-28)
- Coil Rail fires when the button is released instead of by itself once charged. An early release
  fires a weaker shot: power = charge fraction ^ `charge_exponent` (2.41, so 75% charge = 50% power);
  power scales damage, pierce count and energy used.
- The river no longer runs along the same line as the highway.

## Fixes (2026-11-28)
- Both engines now leave a flame trail (one side was being skipped most of the time).
- Buildings are no longer placed on highways, and footprints are smaller so they stay off city streets.

## Milestone 4: Shop and tech tree (2026-11-26)
- Main menu: continue, new game (campaign or single set, Easy/Normal/Hard, save slot), load,
  settings, quit; a debug-only test range.
- Shop between stages: the tech tree drawn per category with locked / affordable / owned / equipped
  states, a details panel with stats compared against the fitted item, buy, sell, equip on LMB or
  RMB, unequip, hull repair and ammo restock. F7 in debug builds adds credits.
- Results screen with a line-by-line credit breakdown, and an end screen with run statistics.
- Full starting tech tree (80 items) in `data/tech/`, including `specials.json`.
- New weapon behaviours: continuous and sweeping beams, charged piercing rail shots, explosive
  splash, parallel twin shots. Six special weapons: homing missiles, wandering rocket swarm,
  torpedo, cluster bombs, bullet-clearing shockwave and proximity mines.
- `data/difficulty.json` (enemy health, damage, bullet speed, fire rate, credits) and the results
  weights in `data/economy.json`.
- Save slots with versioned JSON; set completion unlocks single-set play.
- `--flow-test` plays a whole campaign by itself; 98 rule tests.

## Start menu (2026-11-26)
- The game opens on a start menu with a Start button and the settings; this also cures the cursor
  ring that stayed visible after launch. The earlier timed cursor workarounds are gone.

## Fixes after Milestone 3 feedback (2026-11-26)
- Cursor capture is re-applied on a timer (0.2 to 4 seconds after start and after regaining focus);
  the earlier frame-counted fix finished within a few milliseconds at high framerates.
- Level changes are now obvious: a banner names the set, stage and level, and each level flies over
  its own part of the map (`map_offset` in the level background).

## Milestone 3: Data systems (2026-11-26)
- JSON Schemas for every data type in `data/schemas/`.
- Data validator (`tools\validate.ps1`, and at startup in debug builds): schema checks, id
  cross-references, duplicate ids, tech tree cycles and unreachable nodes, missing asset files.
- Reusable movement patterns (straight, sine, zigzag, swoop and hold, dive, circle, path) and
  attack patterns (aimed fan, ring, spiral, downward fan, bursts) in `data/enemies/patterns.json`.
- Two new enemies built purely from data and patterns: Dart and Sentry Platform.
- Level sets and level timelines from data, with scroll speed changes and stage clear. First real
  stage: Frontier 1 "Coastal Approach". The endless test range is now the hidden `sandbox` set.
- Asset manifest `data/assets.json` for models, sprites, sounds and shield colours, with runtime
  `.glb`, `.ogg` and `.wav` loading and a visible placeholder for anything missing.
- `mods/` override folder for data files and asset entries.
- Hot reload with F6, level select with PgUp and PgDn or `--level=<set>/<number>`.
- `docs/MODDING.md` written; 36 rule tests.

## After Milestone 2 feedback (2026-11-26)
- New low-altitude terrain background (fields, forest, river, roads, city blocks with 3D buildings),
  selected per level with `"background": { "type": "terrain" }`. The test range now uses it.
- Fixed the mouse cursor staying visible at startup.

## Milestone 2: Playable core (2026-11-26)
- Godot 4.7.2 project in `game/`, fixed 240 Hz simulation with interpolated rendering.
- Mouse flying (relative by default, absolute optional), weapon 1 on LMB, weapon 2 on RMB,
  wheel power split in 10% steps with HUD and sound feedback, Esc pause, F3 overlay.
- Reactor, weapon energy pool, shields (Bulwark, Flicker and Mirror tier 1 selectable from the
  pause menu), armor, death and stage restart.
- Pulse Laser I (energy, scales with weapon power) and Chain Gun I (kinetic, spin-up, spread, heat).
- Two enemies (Interceptor Drone, Picket Gunship) in a looping test range, all from JSON in `data/`.
- 3D placeholder models, procedural planet and starfield, glow, bullet and spark effects, screen shake.
- Centered fixed-aspect playfield with HUD side panels; scales on 16:9 and 21:9.
- Synthesized placeholder sounds.
- `--bench` stress benchmark, 23 headless rule tests, `tools/run.ps1`, `tools/build.ps1`, `tools/test.ps1`.
- Direct3D 12 chosen over Vulkan after measurement (see `docs/DECISIONS.md`).
- Known issues: stress scene does not yet hold a stable 240 fps (average is above 460); no special
  weapons, shop, damage numbers or options menu yet; rebinding is not exposed in a menu yet.

## Milestone 1: Questions and plan (2026-11-26)
- Owner questions asked and answered; recorded in `docs/DECISIONS.md`.
- `docs/DESIGN.md` (living design document and technical plan) written.
- Repository structure, `.gitignore`, Git LFS rules, README and doc stubs created.
