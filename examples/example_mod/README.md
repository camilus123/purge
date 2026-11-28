# Example mod

A complete mod that adds one of everything without changing a line of code or any built-in file:

| What | File |
|---|---|
| A weapon family (two tiers, a new column in the shop) | `data/tech/example_weapons.json` |
| An enemy with its own movement and attack pattern | `data/enemies/example.json` |
| A level set with one stage | `data/levels/example/` |
| Looks for the new shots, a model entry, a music track | `assets.json`, `audio/example_theme.wav` |

## Try it

Copy the contents of this folder into the `mods` folder next to the game (so that you get
`mods/assets.json`, `mods/data/...`, `mods/audio/...`), or run `tools\example_mod.ps1 -Install`.
Start the game: "Example" appears as a level set, a campaign gains the stage "Proving Ground" at the
end, and the shop has a "Scatter Pulse" column. `tools\example_mod.ps1 -Remove` takes it out again.

`tools\example_mod.ps1 -Check` installs it, validates all data, flies the stage with the automatic
pilot, and removes it again.

## Using your own music

Put an `.ogg` or `.wav` file in `mods/audio/` and point a music id at it in `mods/assets.json`:

```json
{ "sounds": { "music.stage.frontier": { "file": "audio/my_track.ogg", "volume": 0.8 } } }
```

The ids the game uses are `music.menu`, `music.shop`, `music.boss` and `music.stage.frontier`,
`music.stage.bloom`, `music.stage.pyre`; a level picks its track with its `music` field.
