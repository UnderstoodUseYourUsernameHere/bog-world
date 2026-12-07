Made in Godot 4

# Bog World!

## What it is:

Bog World! is a cranberry farming and water routing game where you flood bog beds, steer floating berries into collectors, and drain the beds dry before your young vines drown!! You gotta juggle opening sluice gates, placing berry nets, sealing leaky soil with levees, and hitting escalating harvest quotas before the 5-minute season ends.

## How to use

Itch demo link: [here]

Or, you can run it yourself:

* Open Godot 4.
* Import the project's `project.godot` file.
* Press Play (▶) at the top, or F5.

## How to Play

On the start screen, pick one of the 3 chapters from the dropdown and choose `Easy`, `Normal`, or `Hard` to start the season.

Controls:

* `1` - `0` and `-` (or click the bottom hotbar): Switch tools (`Inspect`, `Dig`, `Gate`, `Plant`, `Berry Net`, `Erase`, `Pump`, `Paddle Wheel`, `Build Bed`, `Build Levee`, `Express Collector`).
* `LMB` (and drag): Use your selected tool. Dragging works for `Dig`, `Plant`, `Berry Net`, `Erase`, `Build Bed`, and `Build Levee`.
* `RMB`: Quick-toggle any sluice gate without switching tools (and inspects the tile you clicked), also works to configure PADDLE wheels.
* `ESC`: To go into the inspector. 
* `TAB`: Switches between 1x and 4x speed.
* `Space`: Pause / unpause the simulation.
* `U`: Open / close the Upgrades shop (pauses the game while open).
* `M`: Mute / unmute sound effects.
* `R`: Restart the run.

Watch your young vines when a bed is flooded, because they start counting down to drowning right away and flash an orange/red `!` when they're about to die!! Also, manual pumping won't work if even 1 gate on that bed is still open, so close all the gates first (or buy the Smart Pump upgrade).

## Gameplay loop

Start by placing a **Berry Net** (`5`) past a channel fork so water keeps flowing toward the drain (`D`) while your floating berries get diverted into the gold **Collector** (`H`). Then right-click a closed gate (`G`) on a ripe bed to let water flood in. Once the vines release their berries and turn back into young vines, wait for the berries to clear out of the bed, close all the bed gates, and use **Pump** (`7`) to dry the bed out so the young vines can grow again.

Every berry collected gives you cash ( i think `$5` at a normal collector, or `$8` at a built **Express Collector** though this might change depending on your difficulty), and hovering tools shows prices right next to your cursor. Erasing things you built yourself gives a 50% refund, while erasing starter tiles gives nothing so you can't cheat yourself free money like youre in gta.

As you earn cash, open **Upgrades** (`U`) to buy the **Smart Pump** (auto-closes open bed gates when pumping), **Paddle Wheels** (push water and berries forward, click again to rotate it for free, though i dont know what monster would make you need to PAY for that lol), **Bog Expansion** (lets you carve new beds, place **Levees** to stop unsealed beds from seeping into bare soil(this feature is really half baked imo), remove/remodel interior levees, and build Express Collectors), and **Auto-Sluice** (automatically opens ripe beds and closes/drains them once the berries clear out).

Random weather events also show up mid-season (`Spring Rainstorm`, `Jam Festival` for 2x berry money, and `Dry Spell` where reservoirs weaken but vines grow 30% faster). Hit your seasonal quota before the timer runs out to get leftover-time and zero-loss cash bonuses, then either push into the next season, move on to the next map, or keep messing around in **Sandbox** mode.

## Features

* Grid-based water simulation using elevation, water depth, sluice gates, drains, reservoirs, and soil seepage on unsealed beds.
* 3 playable chapters (`Grandma's backyard`, `Mill Spillway`, `Sunken Flats`) with chapter snippets of talking from Aunt Mirzam, Inspector Barbaray, and the Co-op Buyer.
* Easy, Normal, and Hard economy presets configured by easily editable resource files `.tres` configs (`BogConfig`).
* Staggered berry detachment, anti-clumping tile dispersion so fruit forms streams instead of piling into one spot, and smooth visual movement with bounces.
* Vine growth and drowning timers with a warning that increases in like, danger or severity or whatever the more it gets closer to drowning!
* Clickable 11-tool bottom hotbar, hover price/refund cursor tags, and floating `+$` / `-$` popups.
* 4 upgrades including directional rotating Paddle Wheels and full Auto-Sluice bed automation.
* 3 seasonal weather events (rainstorms with rain particles, 2x Jam Festival payouts, and Dry Spells).
* Multi-season progression with speed/zero-loss efficiency bonuses, next-map progression, and endless Sandbox mode.
* Single-slot JSON Save & Load (`user://bog_save.json` / browser IndexedDB) with validation for tiles, berries, timers, upgrades, weather, and active chapter.
* Procedural 16-bit PCM sound effects synthesized in code (`BogAudio`) with zero external audio files.
* And... I dont know, just play the game?

## Credits

* Engine: Godot 4
* Font: ATP Pleasurize (Regular)