# Chemical Conundrum

A 3D educational adventure game made with **Godot 4.4**. You play a young mage, an apprentice alchemist trapped in a castle. Search chests, cupboards, crates and barrels for ingredients, work out from a product's formula which of them are the reactants, and brew real chemical reactions at alchemy cauldrons. Each reaction gives you a potion for your **tool pouch** (or a pair of Fizz Boots). Throw the potions to change the world around you: put out fire, melt ice, light braziers in a dark mine, freeze water into ice and splash chalk ledges onto walls to climb. The game works on **iPads in Safari** (no app install needed), Chromebooks and computers.

## How to play

| | Keyboard / mouse | iPad (touch) |
|---|---|---|
| Move | WASD or arrow keys | Left thumb (a joystick appears where you touch) |
| Look around | Drag with the mouse, or Q / R | Drag on the right side of the screen |
| Jump (press again in mid-air with Fizz Boots) | Space | JUMP button |
| Search / use / brew | E | USE button |
| Choose a potion | 1–5, or click a slot in the pouch | Tap a slot in the pouch |
| Throw the potion | F | THROW button |

**Aim by facing.** A potion flies the way the Mage faces, so walk or turn toward the target and throw. The camera's tilt sets how far: look down to throw close by, look up to throw higher and farther (the potion heads for the first thing on a line from the Mage's head, straight ahead and tilted like the camera). The Mage winds up with the bottle in its hand, and the bottle flies as the arm whips forward. There is no aiming ring and nothing locks on. A potion flies at most about 16 m and can't climb more than about 3 m, so some targets are out of reach until you get closer or higher. Potions refill themselves, so you can throw as many as you like. The wrong potion never breaks anything: the game explains why it didn't work.

## Finding ingredients and choosing reactants

Every room with a cauldron hides **four** ingredients in a **chest**, a **cupboard**, a **crate** and a **barrel** (golden glints drift up from the ones not yet searched). Walk up to one and press **E** (or USE): the lid or doors swing open, the ingredient floats up with its formula, and it goes into your satchel.

Only two of the four are the reactants. Each cauldron shows the **formula of what it makes** over it (for example *Makes H₂O*), and students have to pick the reactants from their satchel by checking the atoms: every kind of atom in the products has to come from the reactants, and no other kind can go in. The other two ingredients are **decoys**, and each one has an element that isn't in the products. Pick one and the cauldron explains why it can't work, for example *"N₂ has nitrogen (N) atoms, but there are no N atoms in H₂O. Atoms can't disappear in a reaction, so N₂ can't be one of the reactants."* Leave a reactant out and it says which atoms would have nothing to come from.

| Cauldron | Makes | Reactants | Decoys |
|---|---|---|---|
| Alchemist's Workshop | H₂O | H₂, O₂ | N₂ (nitrogen gas), CO₂ (carbon dioxide) |
| Great Hall | NaCH₃COO + H₂O + CO₂ | NaHCO₃, CH₃COOH | NaCl (table salt), KNO₃ (saltpeter) |
| The Broken Stair's gallery | Fe₂O₃ | Fe, O₂ | Cu (copper), S (sulfur) |
| Forge | MgO | Mg, O₂ | C (charcoal), Zn (zinc) |
| Frozen Cistern | BaCl₂ + NH₃ + H₂O | Ba(OH)₂ (in the burning storeroom), NH₄Cl | NaOH (lye), CuSO₄ (blue vitriol) |
| Chalk Quarry | CaCO₃ + NaCl | CaCl₂, Na₂CO₃ | K₂CO₃ (potash), MgSO₄ (Epsom salt) |

Once a reaction is brewed, its reactants are used up and its decoys are left by the cauldron, so the satchel only ever holds what the next room needs to choose from.

## Potions and what they do

| Potion | Reaction | Energy | Use it on |
|---|---|---|---|
| Water Flask | 2H₂ + O₂ → 2H₂O | exothermic | a **wall of fire** |
| Fizz Boots (worn, not thrown) | NaHCO₃ + CH₃COOH → NaCH₃COO + H₂O + CO₂ | endothermic | **double jump** up to high places |
| Heat Potion | 4Fe + 3O₂ → 2Fe₂O₃ (rusting, like a hand warmer) | exothermic | a **wall of ice** |
| Flare Potion | 2Mg + O₂ → 2MgO (burning magnesium) | exothermic, gives off light | **the dark**: a few seconds of light where it lands, or a **brazier** it hits, which then keeps burning |
| Frost Potion | Ba(OH)₂ + 2NH₄Cl → BaCl₂ + 2NH₃ + 2H₂O | endothermic | **water**: freezes it into slippery ice you can cross |
| Chalk Potion | CaCl₂ + Na₂CO₃ → CaCO₃ + 2NaCl (a precipitate) | | a **rough stone wall**: hardens into a ledge where it hits (0.6 to 3 m above the floor; your newest 3 stay). It slides off **polished white marble** (smooth white slabs with grey veins, easy to tell from the grey-brown stone). |

## The path through the castle (metroidvania-style)

| # | Where | You need | What you find |
|---|---|---|---|
| 1 | Alchemist's Workshop | | H₂ + O₂ → **Water Flask** |
| 2 | Great Hall | water (fire wall) | baking soda + vinegar → **Fizz Boots** |
| 3 | The Broken Stair | double jump onto a pillar, then ride two **flying books** over the chasm. They fly cover-up, and the stack of pages underneath fans apart a little and closes again | iron + O₂ in the gallery → **Heat Potion** |
| 4 | Forge | heat (ice wall) | magnesium + O₂ → **Flare Potion** |
| 5 | Dark Mine | flare: find and light **all 5 braziers** to open the iron gate out of the mine. One is behind a wall of ice (**heat**). Stone rams slide out of slots in the walls to shove you toward chasms, and iron weights swing over a narrow bridge. Nothing glows: you only see them by flare or brazier light | |
| 6 | Frozen Cistern | water: one ingredient is in a storeroom behind a **wall of fire** | Ba(OH)₂ + NH₄Cl → **Frost Potion** |
| 7 | Chalk Quarry | frost (ice bridge over the cistern) | CaCl₂ + Na₂CO₃ → **Chalk Potion** |
| 8 | The Ember Steps (Hall of Elements) | the quarry's far end is flooded and walled in marble: **frost** a path across, then **chalk** the rough stone under the high walkway and climb. Then **water** on each burning stone, and double jump from stone to stone | the rest of the hall |
| 9 | Hall of Elements | chalk, heat, frost, flare and water (below) | the Riddle Door and the way out |

**The Ember Steps** are the first part of the Hall of Elements. The quarry walkway comes out high on the hall's wall; you drop down onto a little floor, and a pit of glowing coals lies between you and the rest of the hall. Three round stone pillars stand in the pit, and every one of them is on fire. Land on a burning stone and the heat throws you back into the pit. Throw **water** to put each fire out (the water absorbs the flames' thermal energy), then double jump from stone to stone to the floor along the basin. The walls are marble, so chalk can't make a way around.

**The Hall of Elements** is one connected puzzle. The Riddle Door is up on a balcony across a big empty basin, and the hall's walls are polished marble that chalk can't stick to. To get there:

1. Throw **chalk** at the one patch of rough stone, below a ledge with an **ice dam** in an old water pipe, and climb up.
2. Melt the dam with **heat**: the water pours out and fills the basin.
3. **Frost** a path of ice across the water to the island in the middle.
4. On the island, light the low pan of coals under the steam grate with a **flare** (it's too low to stand on and jump up to the balcony),
5. then throw **water** on the hot coals: it boils into a column of steam (a physical change) that carries you up to the balcony.

Answer the **Riddle Door**'s riddles (chemical or physical change?) to open it, and walk out into the sunlight. Each riddle needs one answer: get it wrong and the door explains why, and then asks a **different** riddle instead (no second guess at the same one). It takes 4 right answers, drawn from 18 riddles.

## California NGSS alignment (Middle School, MS-PS1)

| Standard | Where it appears in the game |
|---|---|
| **MS-PS1-1** Develop models to describe the atomic composition of simple molecules and extended structures | *Model the molecule* step: students build H₂O, Fe₂O₃ and CaCO₃ from atoms (CPK-colored balls, with a distractor atom). When the count is right, the lab shows the substance's **real 3D shape** as a turning ball-and-stick model: water bent at 104.5°, one unit of the rust (hematite) crystal with two iron atoms sharing three oxygens, and one unit of chalk with its flat carbonate triangle next to a calcium atom. The two crystals are explained as extended structures. Formulas with brackets, like Ba(OH)₂, are explained when you find them. |
| **MS-PS1-2** Analyze and interpret data on the properties of substances before and after they interact to determine if a chemical reaction has occurred | *Observe* step: gas bubbles, a blinding light, a temperature drop and a solid precipitate as evidence of new substances. Plus the **Riddle Door**: 4 right answers to random chemical-vs-physical change scenarios (a wrong answer brings a different scenario). |
| **MS-PS1-5** Develop and use a model to describe how the total number of atoms does not change in a chemical reaction and thus mass is conserved | *Choosing the reactants* at each cauldron: from the products' formula, students rule out decoys whose atoms aren't in the products. *Balance the equation* step for every reaction, with a live atom-count table (reactants vs. products), and a question on why an open cup loses mass when CO₂ escapes. |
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

**Using a new model?** The game loads models by name, so the export leaves out the ones the code doesn't mention (that keeps the download small). After you add a model to the code, run `python3 tools/export_filter.py` once to update the export settings.

## For teachers: changing the content

All chemistry content (substances, potions, reactions and their decoys, questions, riddles, the "wrong potion" explanations, and the real 3D shapes in `SHAPES`) lives in **`scripts/game_state.gd`**. You can reword facts or add riddles without touching the rest of the code. A shape is a list of atoms with positions in ångströms and a list of bonds; the tests check that its atoms match its formula.

What's hidden in each chest, cupboard, crate and barrel is `STASHES` in **`scripts/level_data.gd`**, and which reaction each room's cauldron makes is `CAULDRONS`. To swap a decoy, change it in the reaction's `"decoys"` list (it needs an entry in `ITEMS`, and an element that isn't in the products) and in `STASHES`; the tests check that the two agree.

The castle layout is text in **`scripts/level_data.gd`**: one character per 2 m × 2 m cell, with a legend at the top of the file.

On top of the furniture drawn in that map, every room gets extra props along its walls (bookcases, tables with potion bottles, barrels, crates). The list for each room is `DRESSING` in **`scripts/level.gd`**. The props are placed automatically and never go next to doorways, chasms, water or puzzle objects, or near a ledge, so they can't block a path or be used as a step to skip a puzzle. Bookcases fill their shelves with books, bottles and jars; the walls get oak beams and posts, little wall shelves (`WALL_SHELF_ROOMS`) and tall tapestries (`TAPESTRY_ROOMS`). None of these have collision, so they can't be climbed.

Which walls are polished marble (no chalk ledges) is `SLICK` and `ROUGH` in `level_data.gd`; the flying books' paths are `BOOKS`; the Ember Steps' stones are `FIRE_STEPS` (set the second value to `false` for a stone that isn't burning). The marble and ice textures are made by `tools/make_textures.py`.

## Project layout

```
assets/kenney/       3D models from Kenney (CC0)
assets/kaykit/       the Mage and its animation packs from KayKit (CC0)
assets/textures/     marble and ice textures (made by tools/make_textures.py)
assets/fonts/        Noto Sans + DejaVu Sans (open font licenses)
scenes/main.tscn     the game scene
scripts/             game code (GDScript)
tests/               automated play-through, screenshot tour, pose gallery
tools/               make_textures.py (marble and ice), export_filter.py (smaller web export)
```

Only the animation packs the game uses (General, MovementBasic and Simulation) go into the web export; the others stay in the project for later.

**Keeping the Dark Mine smooth.** In a web browser the graphics card has to build a new shader the first time something is drawn in a new way, and on an iPad that can freeze the game for a few seconds. So walking into the dark doesn't switch the lamps elsewhere off or turn the glow effect off (either one would make every wall need new shaders): the lamps are dimmed to zero brightness and the glow fades to nothing instead (`_update_darkness` in `scripts/main.gd`).

**A smooth start.** The same shader building used to stall the first minute of play. Now, while the title screen is up, a hidden camera looks around every room once with the Mage in view (`_warm_up` in `scripts/main.gd`), so the shaders are ready before the student presses Begin.

**Keeping every frame light.** Things that matter on an iPad:

- Fire, smoke and sparkle particles use small low-poly bits (`Models.particles`, `Models.dot` and `Models.ring` in `scripts/models.gd`). Godot's default sphere has over 4,000 triangles, and a fire draws it once per particle.
- Only the stone walls, the moving platforms and the Mage cast the moon's shadow, and the moon uses 2 shadow maps instead of 4. Every shadow caster is drawn again for each shadow map.
- On big, sharp screens the 3D scene is drawn at no more than about 1.3 million pixels and stretched to fit; the menus stay sharp (`_fit_3d_resolution`).

**The camera.** The camera only bumps into the castle's walls, floors and ceiling and the closed doors and gates (collision layer `Level.CAMERA_LAYER`), not furniture or moving things. When a wall comes between it and the Mage it moves in at once, then glides back out. Bookcases and market stalls, tall enough for the camera to pass through or skim over, dissolve when it comes close (`Models.near_faded`).

Run the automated play-through. It plays the whole castle with real movement physics, every lab stage and every potion, aims each throw by turning the Mage to face the target and tilting the camera, rides the flying books, dodges the rams and weights, puts out the Ember Steps and checks each puzzle, including that you can't jump past a burning stone and that a wrong riddle answer brings a different riddle. It walks about with the on-screen stick and checks the camera never jumps. It also checks that no piece of furniture, cauldron or brazier can be used as a step up to a high ledge to skip a puzzle:

```bash
godot --headless --path . --fixed-fps 60 res://tests/test_runner.tscn
```

## Credits

- 3D models: **Kenney** (https://kenney.nl): Fantasy Town Kit 2.0, Retro Fantasy Kit and Furniture Kit. Licensed **CC0**.
- The Mage and its animations: **KayKit** by Kay Lousberg (https://kaylousberg.com): the Mage character and the Rig_Medium animation packs. Licensed **CC0**.
- Fonts: **Noto Sans** (SIL Open Font License, `assets/fonts/NotoSans-OFL.txt`) and **DejaVu Sans** (`assets/fonts/DejaVu-LICENSE.txt`).
- Engine: **Godot Engine** (MIT license).
