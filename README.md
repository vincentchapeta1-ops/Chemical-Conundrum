# Chemical Conundrum

A 3D educational adventure game made with **Godot 4.4**. You play an apprentice alchemist trapped in a castle that has sealed itself with fire, ice and iron. Collect ingredients, brew real chemical reactions at alchemy cauldrons, and use what you make to break each barrier. The game works on **iPads in Safari** (no app install needed), Chromebooks and computers.

## How to play

| | Keyboard / mouse | iPad (touch) |
|---|---|---|
| Move | WASD or arrow keys | Left thumb (a joystick appears where you touch) |
| Look around | Drag with the mouse, or Q / R | Drag on the right side of the screen |
| Jump | Space | JUMP button |
| Use / brew | E | USE button |

## The path through the castle (metroidvania-style)

| # | Where | Ingredients | Reaction brewed | Unlocks |
|---|---|---|---|---|
| 1 | Master's Workshop | H₂, O₂ | 2H₂ + O₂ → 2H₂O | Water puts out the **wall of fire** |
| 2 | Pantry (off the Great Hall) | baking soda, vinegar | NaHCO₃ + CH₃COOH → NaCH₃COO + H₂O + CO₂ | **Fizz Boots** (double jump) to reach the balcony |
| 3 | Armory (upstairs) | iron filings, O₂ | 4Fe + 3O₂ → 2Fe₂O₃ | A **heat pack** melts the ice wall; the used pack leaves rust (Fe₂O₃) |
| 4 | Forge (beyond the ice) | aluminum + the rust | Fe₂O₃ + 2Al → Al₂O₃ + 2Fe | **Molten iron** melts the iron portcullis |
| 5 | Gatehouse | (none) | Riddle door: chemical vs. physical change | Escape! |

## California NGSS alignment (Middle School, MS-PS1)

| Standard | Where it appears in the game |
|---|---|
| **MS-PS1-1** Develop models to describe the atomic composition of simple molecules and extended structures | *Model the molecule* step: students build H₂O and Fe₂O₃ from atoms (CPK-colored ball model, with a distractor atom). |
| **MS-PS1-2** Analyze and interpret data on the properties of substances before and after they interact to determine if a chemical reaction has occurred | *Observe* step (gas bubbles, molten metal and white powder as evidence of new substances), plus the **Riddle Door**: 4 random chemical-vs-physical change scenarios (rusting, melting, dissolving, burning, and more). |
| **MS-PS1-5** Develop and use a model to describe how the total number of atoms does not change in a chemical reaction and thus mass is conserved | *Balance the equation* step for every reaction, with a live atom-count table (reactants vs. products). Plus a question on why an open cup loses mass when CO₂ escapes. |
| **MS-PS1-6** Undertake a design project to construct, test, and modify a device that either releases or absorbs thermal energy by chemical processes | *Thermal energy* step: an animated thermometer shows the temperature change, and students classify it as exothermic or endothermic. The heat pack is a real hand-warmer reaction, and baking soda + vinegar is endothermic. |

Every lab screen shows its standard code in the corner. Wrong answers explain the idea and let the student try again. Nothing is "game over".

## Opening the project

1. Install **Godot 4.4** (standard version, not .NET) from https://godotengine.org/download
2. Open Godot → **Import** → choose this folder's `project.godot`.
3. The first import of the 3D models takes a few minutes. Press **F5** (▶) to play.

## Putting it on student iPads

Godot can export the game as a web page that runs in Safari.

1. In Godot: **Editor → Manage Export Templates → Download and Install** (one time).
2. **Project → Export…** → choose **Web (iPad and Chromebook)** → **Export Project** → save into `build/web/`.
3. Host the `build/web` folder on any website. Two easy free options:
   - **GitHub Pages**: this repository's `gh-pages` branch already holds a ready-made build. In GitHub go to **Settings → Pages**, set *Source* to `Deploy from a branch`, pick `gh-pages` and `/ (root)`, then save. Students open `https://<your-username>.github.io/Chemical-Conundrum/`. *(Free accounts need the repository set to Public for Pages. The models are CC0 and the fonts are open-licensed, so that's fine.)*
   - **itch.io**: zip the contents of `build/web`, upload as an HTML game, and tick *"This file will be played in the browser"*.
4. On an iPad, open the link in Safari, then **Share → Add to Home Screen** for a full-screen app icon.

The download is about 30 MB, so it's best to have students open it once before class over good Wi-Fi.

## For teachers: changing the content

All chemistry content (substances, facts, reactions, questions, riddles and gate messages) lives in **`scripts/game_state.gd`**. You can reword facts or add riddles without touching the rest of the code.

The castle layout is text in **`scripts/level_data.gd`**: one character per 2 m × 2 m cell, with a legend at the top of the file.

## Project layout

```
assets/quaternius/   3D models (Quaternius, CC0)
assets/fonts/        Noto Sans + DejaVu Sans (open font licenses)
scenes/main.tscn     the game scene
scripts/             game code (GDScript)
tests/               automated play-through and screenshot tour
```

Run the automated play-through (it plays the whole game and checks every puzzle):

```
godot --headless --path . res://tests/test_runner.tscn
```

## Credits

- 3D models: **Quaternius** (https://quaternius.com): Fantasy Props MegaKit, Medieval Village MegaKit, Modular Character Outfits – Fantasy, Universal Base Characters, Universal Animation Library. Licensed **CC0**.
- Fonts: **Noto Sans** (SIL Open Font License, `assets/fonts/NotoSans-OFL.txt`) and **DejaVu Sans** (`assets/fonts/DejaVu-LICENSE.txt`).
- Engine: **Godot Engine** (MIT license).
