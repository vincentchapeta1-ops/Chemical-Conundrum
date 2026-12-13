# Chemical Conundrum

A 3D educational adventure game made with **Godot 4.4**. You play an apprentice alchemist trapped in a castle. Collect ingredients and brew real chemical reactions at alchemy cauldrons. Each reaction gives you a potion for your **tool pouch** (or a pair of Fizz Boots). Throw the potions to change the world around you: put out fire, melt ice, light braziers in a dark mine, freeze water into ice and splash chalk ledges onto walls to climb. The game works on **iPads in Safari** (no app install needed), Chromebooks and computers.

## How to play

| | Keyboard / mouse | iPad (touch) |
|---|---|---|
| Move | WASD or arrow keys | Left thumb (a joystick appears where you touch) |
| Look around | Drag with the mouse, or Q / R | Drag on the right side of the screen |
| Jump (press again in mid-air with Fizz Boots) | Space | JUMP button |
| Use / brew | E | USE button |
| Choose a potion | 1–5, or click a slot in the pouch | Tap a slot in the pouch |
| Throw the potion | F | THROW button |

While a potion is selected, a ring shows where it will land, with dots along its arc. Turn to aim, and look up or down to throw farther or closer. When you face something the potion can affect (a wall of fire or ice, water to freeze, a brazier), the throw locks on to it and the ring pulses. Chalk never locks on: you place it yourself, and a ghost ledge shows where it will form (the ring turns red where chalk won't stick). Potions refill themselves, so you can throw as many as you like. The wrong potion never breaks anything: the game explains why it didn't work.

## Potions and what they do

| Potion | Reaction | Energy | Use it on |
|---|---|---|---|
| Water Flask | 2H₂ + O₂ → 2H₂O | exothermic | a **wall of fire** |
| Fizz Boots (worn, not thrown) | NaHCO₃ + CH₃COOH → NaCH₃COO + H₂O + CO₂ | endothermic | **double jump** up to high places |
| Heat Potion | 4Fe + 3O₂ → 2Fe₂O₃ (rusting, like a hand warmer) | exothermic | a **wall of ice** |
| Flare Potion | 2Mg + O₂ → 2MgO (burning magnesium) | exothermic, gives off light | **the dark**: a few seconds of light where it lands, or a **brazier** it hits, which then keeps burning |
| Frost Potion | Ba(OH)₂ + 2NH₄Cl → BaCl₂ + 2NH₃ + 2H₂O | endothermic | **water**: freezes it into slippery ice you can cross |
| Chalk Potion | CaCl₂ + Na₂CO₃ → CaCO₃ + 2NaCl (a precipitate) | | a **rough stone wall**: hardens into a ledge where it hits (0.6 to 3 m above the floor; your newest 3 stay). It slides off polished marble. |

## The path through the castle (metroidvania-style)

| # | Where | You need | What you find |
|---|---|---|---|
| 1 | Alchemist's Workshop | | H₂ + O₂ → **Water Flask** |
| 2 | Great Hall | water (fire wall) | baking soda + vinegar → **Fizz Boots** |
| 3 | The Broken Stair | double jump onto a pillar, then ride two **flying books** (they flap their covers) over the chasm | iron + O₂ in the gallery → **Heat Potion** |
| 4 | Forge | heat (ice wall) | magnesium + O₂ → **Flare Potion** |
| 5 | Dark Mine | flare: light its 5 braziers one by one. Stone rams shove you toward chasms and iron weights swing over a narrow bridge | |
| 6 | Frozen Cistern | | Ba(OH)₂ + NH₄Cl → **Frost Potion** |
| 7 | Chalk Quarry | frost (ice bridge over the water) | CaCl₂ + Na₂CO₃ → **Chalk Potion** |
| 8 | Hall of Elements | chalk (a ledge below the walkway that's too high to jump) | the final room |

**The Hall of Elements** is one connected puzzle. The Riddle Door is up on a balcony across a big empty basin, and the hall's walls are polished marble that chalk can't stick to. To get there:

1. Throw **chalk** at the one patch of rough stone, below a ledge with an **ice dam** in an old water pipe, and climb up.
2. Melt the dam with **heat**: the water pours out and fills the basin.
3. **Frost** a path of ice across the water to the island in the middle.
4. On the island, light the coals under the steam grate with a **flare**,
5. then throw **water** on the hot coals: it boils into a column of steam (a physical change) that carries you up to the balcony.

Answer the **Riddle Door**'s riddles (chemical or physical change?) to escape into the sunlight.

## California NGSS alignment (Middle School, MS-PS1)

| Standard | Where it appears in the game |
|---|---|
| **MS-PS1-1** Develop models to describe the atomic composition of simple molecules and extended structures | *Model the molecule* step: students build H₂O, Fe₂O₃ and CaCO₃ from atoms (CPK-colored ball model, with a distractor atom). Formulas with brackets, like Ba(OH)₂, are explained when you pick them up. |
| **MS-PS1-2** Analyze and interpret data on the properties of substances before and after they interact to determine if a chemical reaction has occurred | *Observe* step: gas bubbles, a blinding light, a temperature drop and a solid precipitate as evidence of new substances. Plus the **Riddle Door**: 4 random chemical-vs-physical change scenarios. |
| **MS-PS1-5** Develop and use a model to describe how the total number of atoms does not change in a chemical reaction and thus mass is conserved | *Balance the equation* step for every reaction, with a live atom-count table (reactants vs. products), and a question on why an open cup loses mass when CO₂ escapes. |
| **MS-PS1-6** Undertake a design project to construct, test, and modify a device that either releases or absorbs thermal energy by chemical processes | *Thermal energy* step: an animated thermometer shows the temperature change and students classify it as exothermic or endothermic. Then they *use* the energy: exothermic potions melt ice, an endothermic one freezes water. The heat potion is the real hand-warmer reaction, and the frost potion is a classic classroom demonstration that freezes a wet flask to the table. |

Every lab screen shows its standard code in the corner. Wrong answers explain the idea and let the student try again. Nothing is "game over": falling into a chasm or the freezing water just puts you back on solid ground.

## Opening the project

1. Install **Godot 4.4** (standard version, not .NET) from https://godotengine.org/download
2. Open Godot → **Import** → choose this folder's `project.godot`.
3. The first import of the 3D models takes a minute or two. Press **F5** (▶) to play.

## Putting it on student iPads

Godot can export the game as a web page that runs in Safari.

1. In Godot: **Editor → Manage Export Templates → Download and Install** (one time).
2. **Project → Export…** → choose **Web (iPad and Chromebook)** → **Export Project** → save into `build/web/`.
3. Host the `build/web` folder on any website. Two easy free options:
   - **GitHub Pages**: this repository's `gh-pages` branch already holds a ready-made build. In GitHub go to **Settings → Pages**, set *Source* to `Deploy from a branch`, pick `gh-pages` and `/ (root)`, then save. Students open `https://<your-username>.github.io/Chemical-Conundrum/`. *(Free accounts need the repository set to Public for Pages. The models are CC0 and the fonts are open-licensed, so that's fine.)*
   - **itch.io**: zip the contents of `build/web`, upload as an HTML game, and tick *"This file will be played in the browser"*.
4. On an iPad, open the link in Safari, then **Share → Add to Home Screen** for a full-screen app icon.

It's best to have students open the game once before class over good Wi-Fi, so the download is cached.

**Using a new Kenney model?** The game loads models by name, so the export leaves out the ones the code doesn't mention (that keeps the download small). After you add a model to the code, run `python3 tools/export_filter.py` once to update the export settings.

## For teachers: changing the content

All chemistry content (substances, potions, reactions, questions, riddles and the "wrong potion" explanations) lives in **`scripts/game_state.gd`**. You can reword facts or add riddles without touching the rest of the code.

The castle layout is text in **`scripts/level_data.gd`**: one character per 2 m × 2 m cell, with a legend at the top of the file.

On top of the furniture drawn in that map, every room gets extra props along its walls (bookcases, tables with potion bottles, barrels, crates). The list for each room is `DRESSING` in **`scripts/level.gd`**. The props are placed automatically and never go next to doorways, chasms, water or puzzle objects, or near a ledge, so they can't block a path or be used as a step to skip a puzzle. Bookcases fill their shelves with books, bottles and jars; the walls get oak beams and posts, little wall shelves (`WALL_SHELF_ROOMS`) and tall tapestries (`TAPESTRY_ROOMS`). None of these have collision, so they can't be climbed.

Which walls are polished marble (no chalk ledges) is `SLICK` and `ROUGH` in `level_data.gd`; the flying books' paths are `BOOKS`.

## Project layout

```
assets/kenney/       3D models from Kenney (CC0)
assets/characters/   the two apprentices' skins (made by tools/make_skins.py)
assets/fonts/        Noto Sans + DejaVu Sans (open font licenses)
scenes/main.tscn     the game scene
scripts/             game code (GDScript)
tests/               automated play-through, screenshot tour, character gallery
tools/               make_skins.py (apprentice skins), export_filter.py (smaller web export)
```

Run the automated play-through. It plays the whole castle with real movement physics, every lab stage and every potion, aims free throws with the landing ring, rides the flying books, dodges the rams and weights, and checks each puzzle:

```bash
godot --headless --path . --fixed-fps 60 res://tests/test_runner.tscn
```

## Credits

- 3D models: **Kenney** (https://kenney.nl): Fantasy Town Kit 2.0, Retro Fantasy Kit, Furniture Kit and Animated Characters: Protagonists. Licensed **CC0**. The apprentices' skins are remixed from the Protagonists skins.
- Fonts: **Noto Sans** (SIL Open Font License, `assets/fonts/NotoSans-OFL.txt`) and **DejaVu Sans** (`assets/fonts/DejaVu-LICENSE.txt`).
- Engine: **Godot Engine** (MIT license).
