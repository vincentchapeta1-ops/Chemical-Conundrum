extends Node
## Global game state (autoload "GameState"): inventory, potions, abilities, chemistry content.
##
## All chemistry content lives in this file so a teacher can edit facts,
## questions and reactions without touching the game code.
## Standards: California NGSS MS-PS1-1, MS-PS1-2, MS-PS1-5, MS-PS1-6.

signal inventory_changed
signal toast(text: String)

# ------------------------------------------------------------------ Substances
## "formula" is used for atom counting; "kind" chooses the pickup model (flask or jar).
const ITEMS := {
	"H2": {"name": "Hydrogen gas", "formula": "H2", "kind": "flask", "color": Color(0.55, 0.8, 1.0),
		"fact": "Hydrogen gas is made of molecules with 2 hydrogen atoms bonded together: H₂."},
	"O2": {"name": "Oxygen gas", "formula": "O2", "kind": "flask", "color": Color(1.0, 0.45, 0.45),
		"fact": "Oxygen gas is made of molecules with 2 oxygen atoms: O₂. About 21% of air is oxygen."},
	"NaHCO3": {"name": "Baking soda", "formula": "NaHCO3", "kind": "jar", "color": Color(0.95, 0.95, 0.9),
		"fact": "Baking soda (sodium bicarbonate) is a white powder. Each unit has 1 Na, 1 H, 1 C and 3 O atoms."},
	"CH3COOH": {"name": "Vinegar", "formula": "CH3COOH", "kind": "flask", "color": Color(0.95, 0.85, 0.45),
		"fact": "Vinegar is mostly water plus acetic acid, CH₃COOH. It smells sour and has a low pH."},
	"Fe": {"name": "Iron filings", "formula": "Fe", "kind": "jar", "color": Color(0.5, 0.5, 0.55),
		"fact": "Iron (Fe) is an element, made of only one kind of atom. Iron filings are tiny bits of iron metal."},
	"Mg": {"name": "Magnesium ribbon", "formula": "Mg", "kind": "jar", "color": Color(0.82, 0.84, 0.9),
		"fact": "Magnesium (Mg) is a light, shiny gray metal and a pure element. It burns with a blinding white light!"},
	"Ba(OH)2": {"name": "Barium hydroxide", "formula": "Ba(OH)2", "kind": "jar", "color": Color(0.85, 0.95, 1.0),
		"fact": "Barium hydroxide is a white crystal. The (OH)₂ means it has TWO OH groups: 1 Ba, 2 O and 2 H atoms."},
	"NH4Cl": {"name": "Sal ammoniac", "formula": "NH4Cl", "kind": "jar", "color": Color(0.75, 1.0, 0.85),
		"fact": "Sal ammoniac (ammonium chloride, NH₄Cl) was a favorite substance of real alchemists. It has 1 N, 4 H and 1 Cl atom."},
	"CaCl2": {"name": "Calcium chloride solution", "formula": "CaCl2", "kind": "flask", "color": Color(0.8, 0.9, 1.0),
		"fact": "Calcium chloride (CaCl₂) dissolves in water to make a clear liquid. It is used to melt ice on roads."},
	"Na2CO3": {"name": "Washing soda solution", "formula": "Na2CO3", "kind": "flask", "color": Color(0.7, 0.85, 0.95),
		"fact": "Washing soda (sodium carbonate, Na₂CO₃) dissolves in water to make a clear liquid. It is used to clean laundry."},
	# Decoys: hidden in the same rooms as the real reactants. Each one has an
	# element that isn't in that room's products, so it can't be a reactant.
	"N2": {"name": "Nitrogen gas", "formula": "N2", "kind": "flask", "color": Color(0.6, 0.65, 1.0),
		"fact": "Nitrogen gas is made of N₂ molecules: 2 nitrogen atoms. About 78% of the air you breathe is nitrogen."},
	"CO2": {"name": "Carbon dioxide gas", "formula": "CO2", "kind": "flask", "color": Color(0.78, 0.78, 0.85),
		"fact": "Carbon dioxide (CO₂) has 1 carbon atom and 2 oxygen atoms. You breathe it out, and it makes the bubbles in soda."},
	"NaCl": {"name": "Table salt", "formula": "NaCl", "kind": "jar", "color": Color(0.98, 0.98, 1.0),
		"fact": "Table salt is sodium chloride, NaCl: 1 sodium atom for every chlorine atom."},
	"KNO3": {"name": "Saltpeter", "formula": "KNO3", "kind": "jar", "color": Color(0.95, 0.88, 0.75),
		"fact": "Saltpeter (potassium nitrate, KNO₃) has 1 K, 1 N and 3 O atoms. It is used in plant fertilizer."},
	"Cu": {"name": "Copper filings", "formula": "Cu", "kind": "jar", "color": Color(0.85, 0.5, 0.3),
		"fact": "Copper (Cu) is a reddish metal and a pure element. Electrical wires are made of it."},
	"S": {"name": "Sulfur", "formula": "S", "kind": "jar", "color": Color(0.95, 0.88, 0.25),
		"fact": "Sulfur (S) is a yellow element. Alchemists called it brimstone."},
	"C": {"name": "Charcoal", "formula": "C", "kind": "jar", "color": Color(0.2, 0.2, 0.22),
		"fact": "Charcoal is almost pure carbon (C). It burns slowly with a red glow, not a bright white light."},
	"Zn": {"name": "Zinc dust", "formula": "Zn", "kind": "jar", "color": Color(0.7, 0.73, 0.78),
		"fact": "Zinc (Zn) is a bluish-gray metal and a pure element. A coat of zinc keeps steel nails from rusting."},
	"NaOH": {"name": "Lye", "formula": "NaOH", "kind": "jar", "color": Color(0.92, 0.95, 1.0),
		"fact": "Lye (sodium hydroxide, NaOH) has 1 Na, 1 O and 1 H atom. It is used to make soap."},
	"CuSO4": {"name": "Blue vitriol", "formula": "CuSO4", "kind": "jar", "color": Color(0.25, 0.55, 0.95),
		"fact": "Blue vitriol (copper sulfate, CuSO₄) makes bright blue crystals. It has 1 Cu, 1 S and 4 O atoms."},
	"K2CO3": {"name": "Potash solution", "formula": "K2CO3", "kind": "flask", "color": Color(0.85, 0.8, 0.68),
		"fact": "Potash (potassium carbonate, K₂CO₃) was made from wood ashes. It has 2 K, 1 C and 3 O atoms."},
	"MgSO4": {"name": "Epsom salt solution", "formula": "MgSO4", "kind": "flask", "color": Color(0.75, 0.95, 0.88),
		"fact": "Epsom salt (magnesium sulfate, MgSO₄) dissolves in water. It has 1 Mg, 1 S and 4 O atoms."},
	# Products (named here so the lab can say what they are)
	"H2O": {"name": "Water", "formula": "H2O", "kind": "flask", "color": Color(0.3, 0.6, 1.0),
		"fact": "Each water molecule has 2 hydrogen atoms bonded to 1 oxygen atom."},
	"Fe2O3": {"name": "Rust (iron oxide)", "formula": "Fe2O3", "kind": "jar", "color": Color(0.7, 0.3, 0.15),
		"fact": "Rust is iron oxide, Fe₂O₃. It is a new substance, with different properties than iron metal."},
	"MgO": {"name": "Magnesium oxide", "formula": "MgO", "kind": "jar", "color": Color(1, 1, 1),
		"fact": "Magnesium oxide is a crumbly white powder."},
	"NH3": {"name": "Ammonia", "formula": "NH3", "kind": "flask", "color": Color(0.8, 1, 0.9),
		"fact": "Ammonia is a gas with a very strong smell."},
	"CaCO3": {"name": "Chalk (calcium carbonate)", "formula": "CaCO3", "kind": "jar", "color": Color(0.97, 0.96, 0.9),
		"fact": "Calcium carbonate is chalk. Limestone, marble and seashells are made of it too."},
}

# ------------------------------------------------------------------ Potions
## What you can throw from your tool pouch. Every potion refills itself, so
## once you brew it you can throw it as often as you like.
const POTIONS := {
	"water": {"name": "Water Flask", "color": Color(0.3, 0.6, 1.0),
		"use": "Throw it on fire. Water absorbs the fire's thermal energy and smothers the flames."},
	"heat": {"name": "Heat Potion", "color": Color(1.0, 0.45, 0.15),
		"use": "Exothermic! It RELEASES thermal energy for a long time. Throw it at ice to melt it."},
	"flare": {"name": "Flare Potion", "color": Color(1.0, 0.97, 0.8),
		"use": "Burning magnesium gives off a brilliant white LIGHT for a few seconds. Land it ON a brazier to light it for good."},
	"frost": {"name": "Frost Potion", "color": Color(0.55, 0.9, 1.0),
		"use": "Endothermic! It ABSORBS thermal energy. Throw it at water to freeze ice platforms."},
	"stone": {"name": "Chalk Potion", "color": Color(0.95, 0.94, 0.88),
		"use": "A precipitate! Two liquids make a solid that hardens into a ledge on a ROUGH stone wall (it slides off polished white marble). Look at the wall, throw, then climb."},
}
const POTION_ORDER := ["water", "heat", "flare", "frost", "stone"]

# ------------------------------------------------------------------ Reactions
## Each room's cauldron makes one reaction's products (LevelData.CAULDRONS).
## The student has to work out, from the products' formulas, which substances
## in the satchel are the reactants. "decoys" are hidden in the same room: each
## has an element that isn't in the products, so it can't be a reactant
## (atoms are conserved).
## Each reaction runs a list of lab "stages":
##   model   – MS-PS1-1  build one molecule of `model_target` from atoms
##   balance – MS-PS1-5  conserve atoms by choosing coefficients
##   observe – MS-PS1-2  multiple-choice evidence question(s)
##   energy  – MS-PS1-6  read the thermometer: released or absorbed?
## "potion" goes into the tool pouch; "ability" unlocks a power.
const REACTIONS := [
	{
		"id": "water", "title": "Making water", "type": "Synthesis",
		"reactants": ["H2", "O2"], "products": ["H2O"], "answer": [2, 1, 2],
		"decoys": ["N2", "CO2"],
		"stages": ["model", "balance", "energy"],
		"model_target": "H2O",
		"temp": [20, 95],
		"potion": "water",
		"fact": "Two substances combined into one new substance. Hydrogen burns in oxygen to make water and releases lots of energy. Some rockets use this reaction!",
	},
	{
		"id": "fizz", "title": "Baking soda + vinegar", "type": "Gas-forming",
		"reactants": ["NaHCO3", "CH3COOH"], "products": ["NaCH3COO", "H2O", "CO2"], "answer": [1, 1, 1, 1, 1],
		"decoys": ["NaCl", "KNO3"],
		"stages": ["observe", "balance", "energy"],
		"questions": ["fizz_evidence", "fizz_mass"],
		"temp": [20, 14],
		"ability": "double_jump",
		"fact": "The bubbles are a NEW substance: carbon dioxide gas (CO₂). The reaction also absorbs thermal energy, so the mixture gets colder. Your boots now store the fizz, so you can DOUBLE JUMP!",
	},
	{
		"id": "heat", "title": "Heat potion (rusting iron)", "type": "Synthesis (oxidation)",
		"reactants": ["Fe", "O2"], "products": ["Fe2O3"], "answer": [4, 3, 2],
		"decoys": ["Cu", "S"],
		"stages": ["model", "balance", "energy"],
		"model_target": "Fe2O3",
		"temp": [20, 60],
		"potion": "heat",
		"fact": "Iron combines with oxygen to make rust. Rusting usually happens slowly, but fine iron filings rust quickly, so they release thermal energy fast. Real hand warmers work exactly like this!",
	},
	{
		"id": "flare", "title": "Flare potion (burning magnesium)", "type": "Synthesis (combustion)",
		"reactants": ["Mg", "O2"], "products": ["MgO"], "answer": [2, 1, 2],
		"decoys": ["C", "Zn"],
		"stages": ["observe", "balance", "energy"],
		"questions": ["flare_evidence"],
		"temp": [20, 3000],
		"potion": "flare",
		"fact": "Magnesium burns in oxygen to make magnesium oxide. The reaction releases energy as thermal energy AND as a blinding white light. Old cameras used burning magnesium as a flash!",
	},
	{
		"id": "frost", "title": "Frost potion (an ice-cold reaction)", "type": "Double replacement",
		"reactants": ["Ba(OH)2", "NH4Cl"], "products": ["BaCl2", "NH3", "H2O"], "answer": [1, 2, 1, 2, 2],
		"decoys": ["NaOH", "CuSO4"],
		"stages": ["observe", "balance", "energy"],
		"questions": ["frost_evidence"],
		"temp": [20, -20],
		"potion": "frost",
		"fact": "These two solids react and ABSORB so much thermal energy from their surroundings that the flask gets colder than ice. Scientists use this reaction to freeze a flask to a wet wooden board!",
	},
	{
		"id": "stone", "title": "Chalk potion (a precipitate)", "type": "Double replacement",
		"reactants": ["CaCl2", "Na2CO3"], "products": ["CaCO3", "NaCl"], "answer": [1, 1, 1, 2],
		"decoys": ["K2CO3", "MgSO4"],
		"stages": ["observe", "model", "balance"],
		"questions": ["stone_evidence"],
		"model_target": "CaCO3",
		"potion": "stone",
		"fact": "Two clear liquids made a solid! A solid that forms when two solutions react is called a PRECIPITATE. This one is chalk (calcium carbonate). When it dries, it is hard enough to stand on.",
	},
]

## Multiple-choice questions. The first answer listed is correct; choices are shuffled.
const QUESTIONS := {
	"fizz_evidence": {
		"standard": "MS-PS1-2",
		"q": "You mix baking soda and vinegar. It foams and bubbles! Which observation is the best evidence that a NEW substance formed?",
		"choices": ["Bubbles of gas appeared that were not there before",
			"The baking soda got wet",
			"The mixture is in a glass container",
			"The vinegar still smells a little sour"],
		"explain": "A gas appearing is evidence of a chemical reaction. The gas has different properties than the starting substances, so it is a new substance (CO₂).",
	},
	"fizz_mass": {
		"standard": "MS-PS1-5",
		"q": "You do this reaction in an OPEN cup on a scale. The mass goes from 150 g to 147 g. Why did the mass go down?",
		"choices": ["CO₂ gas escaped into the air, so its atoms left the cup",
			"Some atoms were destroyed by the reaction",
			"The reaction turned matter into energy",
			"Vinegar weighs less after it is mixed"],
		"explain": "Atoms are never created or destroyed. In a SEALED bottle the mass would stay at 150 g. The 3 g of gas just floated away.",
	},
	"flare_evidence": {
		"standard": "MS-PS1-2",
		"q": "A strip of shiny gray magnesium burns with a blinding light. Afterward there is only a crumbly white powder. What does this show?",
		"choices": ["A new substance formed, because its properties are different from the metal's",
			"Nothing new formed. The magnesium just changed shape",
			"The magnesium melted, but it is still magnesium",
			"The light was the magnesium atoms being destroyed"],
		"explain": "Shiny, bendable metal turned into a crumbly white powder. New properties mean a new substance: magnesium oxide. The atoms weren't destroyed; they joined with oxygen.",
	},
	"frost_evidence": {
		"standard": "MS-PS1-2",
		"q": "You stir two white powders together. The mixture turns slushy, the flask gets frosty cold, and there is a strong smell like window cleaner. Which observations are evidence of a chemical reaction?",
		"choices": ["The temperature dropped and a new smell (a new gas) appeared",
			"Both powders were white before you mixed them",
			"The powders were stirred with a spoon",
			"The flask is made of glass"],
		"explain": "A temperature change and a new gas are both signs of a chemical reaction. The smell is ammonia (NH₃), a brand-new substance.",
	},
	"stone_evidence": {
		"standard": "MS-PS1-2",
		"q": "You pour one clear liquid into another clear liquid. The mixture turns cloudy, and a white solid sinks to the bottom. What is the white solid?",
		"choices": ["A precipitate: a NEW solid made by the reaction",
			"Some of the liquid froze into ice",
			"Dust that fell into the flask",
			"It was hiding in the liquid all along"],
		"explain": "A solid forming from two liquids is evidence of a chemical reaction. The solid is called a precipitate. Here it is chalk (calcium carbonate).",
	},
}

## The riddle door (MS-PS1-2): chemical or physical change? You need RIDDLE_COUNT
## right answers; a wrong one brings a different riddle from this list.
const CHANGES := [
	{"text": "An iron nail left in the rain turns red-brown and flaky.", "chemical": true,
		"why": "Rust is a new substance with new properties."},
	{"text": "An ice cube melts into a puddle.", "chemical": false,
		"why": "It is still water (H₂O), just in a different state."},
	{"text": "Sugar stirred into tea seems to disappear.", "chemical": false,
		"why": "The sugar dissolved. Its molecules are still sugar, and you can still taste it."},
	{"text": "Wood in a fireplace burns into ash and smoke.", "chemical": true,
		"why": "Burning makes new substances (ash, CO₂ and water vapor) and releases energy."},
	{"text": "A glass bottle shatters into pieces.", "chemical": false,
		"why": "Every piece is still glass. Only the shape changed."},
	{"text": "Bread dough rises because yeast makes gas bubbles.", "chemical": true,
		"why": "Yeast changes sugar into new substances, including CO₂ gas."},
	{"text": "A copper statue slowly turns green.", "chemical": true,
		"why": "Copper reacts with air to make a new green substance."},
	{"text": "Water boils and turns into steam.", "chemical": false,
		"why": "Steam is still H₂O. Only the state changed, from liquid to gas."},
	{"text": "Two clear liquids are mixed, and a cloudy white solid appears.", "chemical": true,
		"why": "A new solid (a precipitate) formed from the two liquids."},
	{"text": "A puddle in the cistern freezes into a sheet of ice.", "chemical": false,
		"why": "Ice is still H₂O. Freezing only changes the state, from liquid to solid."},
	{"text": "Baking soda and vinegar are mixed, and they fizz and foam.", "chemical": true,
		"why": "The bubbles are a new gas, CO₂, that wasn't there before."},
	{"text": "A match is struck and bursts into flame.", "chemical": true,
		"why": "Burning makes new substances (smoke, ash and CO₂) and gives off light and thermal energy."},
	{"text": "A sliced apple left on the table turns brown.", "chemical": true,
		"why": "The apple reacts with oxygen in the air and makes new brown substances."},
	{"text": "An egg is fried, and the clear part turns white and solid.", "chemical": true,
		"why": "Heat turns the egg into new substances. You can't turn it back into a raw egg."},
	{"text": "A sheet of paper is torn into tiny pieces.", "chemical": false,
		"why": "Every piece is still paper. Only the size and shape changed."},
	{"text": "A chocolate bar melts in a warm hand.", "chemical": false,
		"why": "It is still chocolate, just a liquid now. It hardens again when it cools."},
	{"text": "A cold mirror fogs up with tiny drops of water.", "chemical": false,
		"why": "Water vapor in the air condensed into liquid drops. It is still H₂O."},
	{"text": "A lump of clay is squashed flat.", "chemical": false,
		"why": "It is still the same clay. Only its shape changed."},
]
const RIDDLE_COUNT := 4

# ------------------------------------------------------------------ Obstacles
## Walls that block doorways. "needs" is the potion that clears them.
const GATES := {
	"F": {"name": "Wall of fire", "obstacle": "fire", "needs": "water",
		"locked": "Magical fire blocks the doorway. What puts out fire? Maybe you can MAKE some...",
		"opened": "Sssss! The water absorbs thermal energy from the flames, and the fire goes out!"},
	"I": {"name": "Wall of ice", "obstacle": "ice", "needs": "heat",
		"locked": "A thick wall of magic ice. You need a reaction that RELEASES thermal energy (exothermic).",
		"opened": "Thermal energy flows from the hot potion into the cold ice, and the ice melts away!"},
}

## What happens when you throw the WRONG potion at something: obstacle -> potion -> message.
const WRONG := {
	"fire": {
		"heat": "WHOOSH! That potion RELEASES thermal energy, so the fire burns even hotter!",
		"flare": "The burning magnesium just adds more fire! You need something that soaks up the heat.",
		"frost": "The frost crystals sizzle away. The fire is too big; you need lots of water to soak and smother it.",
		"stone": "The chalk splatters on the fire, but magic flames burn right through it.",
	},
	"ice": {
		"water": "Splash! The water just freezes onto the ice. You need a reaction that RELEASES thermal energy.",
		"frost": "That potion ABSORBS thermal energy (endothermic), so the ice gets even colder!",
		"flare": "A brilliant flash! But burning magnesium is over in a moment, not long enough to melt this thick ice. The heat potion releases thermal energy for a long time.",
		"stone": "Thunk. The chalk bounces off the ice.",
	},
	"dark": {
		"water": "Splash... somewhere in the dark. Water doesn't give off light.",
		"heat": "You feel warmth, but you still can't see. A heat pack gets warm, but it doesn't glow.",
		"frost": "Brrr. Nothing to see here... literally. You need a reaction that gives off LIGHT.",
		"stone": "You hear the chalk land somewhere in the dark. You need a reaction that gives off LIGHT.",
	},
	"water": {
		"water": "Splash! More water just makes more water.",
		"heat": "The water gets a little warmer. To make ice, you need to ABSORB thermal energy from the water (endothermic).",
		"flare": "A flash of light, then a hiss. Burning releases thermal energy, which won't freeze water.",
		"stone": "Glub glub... the chalk sinks to the bottom. You need a way to turn the water itself into solid ice.",
	},
}

## Atom colors (CPK convention), names, and how big to draw them in the
## molecule builder (radius in ångströms, scaled down for a ball-and-stick).
const ATOMS := {
	"H": {"name": "Hydrogen", "color": Color(0.95, 0.95, 0.95), "size": 0.25},
	"O": {"name": "Oxygen", "color": Color(0.9, 0.15, 0.15), "size": 0.4},
	"C": {"name": "Carbon", "color": Color(0.25, 0.25, 0.25), "size": 0.38},
	"N": {"name": "Nitrogen", "color": Color(0.2, 0.35, 0.95), "size": 0.39},
	"Na": {"name": "Sodium", "color": Color(0.67, 0.36, 0.95), "size": 0.55},
	"Mg": {"name": "Magnesium", "color": Color(0.2, 0.75, 0.2), "size": 0.5},
	"Cl": {"name": "Chlorine", "color": Color(0.2, 0.9, 0.3), "size": 0.47},
	"Ca": {"name": "Calcium", "color": Color(0.3, 0.55, 0.3), "size": 0.58},
	"Fe": {"name": "Iron", "color": Color(0.88, 0.4, 0.2), "size": 0.52},
	"Ba": {"name": "Barium", "color": Color(0.1, 0.65, 0.55), "size": 0.65},
	"K": {"name": "Potassium", "color": Color(0.56, 0.25, 0.83), "size": 0.62},
	"S": {"name": "Sulfur", "color": Color(1.0, 0.85, 0.2), "size": 0.46},
	"Cu": {"name": "Copper", "color": Color(0.78, 0.5, 0.2), "size": 0.5},
	"Zn": {"name": "Zinc", "color": Color(0.49, 0.5, 0.69), "size": 0.48},
}

## The real 3D shape the lab shows once a model has the right atoms. Atom
## positions are in ångströms (1 Å = 0.1 nanometres), measured from real
## molecules and crystals. Bonds join two atoms (by their place in the list);
## "dashed" marks an electric pull between a metal and a group of atoms
## rather than a bond they share. A formula missing here shows no picture.
const SHAPES := {
	# Bent: O-H bonds 0.96 Å, 104.5° apart.
	"H2O": {
		"atoms": [["O", Vector3(0, 0, 0)], ["H", Vector3(-0.757, -0.586, 0)], ["H", Vector3(0.757, -0.586, 0)]],
		"bonds": [[0, 1], [0, 2]],
		"about": "A water molecule is BENT, like a V. The oxygen atom is in the middle, and the two hydrogen atoms stick out from it at an angle of about 104.5°.",
	},
	# Rust (hematite) is a crystal. In it, iron atoms come in pairs 2.9 Å apart
	# that share a triangle of three oxygen atoms (Fe-O about 2.1 Å).
	"Fe2O3": {
		"crystal": true,
		"atoms": [["Fe", Vector3(-1.45, 0, 0)], ["Fe", Vector3(1.45, 0, 0)],
			["O", Vector3(0, 0, 1.52)], ["O", Vector3(0, -1.316, -0.76)], ["O", Vector3(0, 1.316, -0.76)]],
		"bonds": [[0, 2], [0, 3], [0, 4], [1, 2], [1, 3], [1, 4]],
		"about": "Rust isn't made of separate molecules. It's a CRYSTAL: iron and oxygen atoms packed in a pattern that repeats over and over. This is one unit of it (2 Fe and 3 O) as it sits in the crystal: two iron atoms share a triangle of three oxygen atoms between them.",
	},
	# Chalk (calcite) is a crystal too: calcium next to flat carbonate groups
	# (C-O 1.29 Å, 120° apart).
	"CaCO3": {
		"crystal": true,
		"atoms": [["C", Vector3(0, 0, 0)], ["O", Vector3(-1.29, 0, 0)], ["O", Vector3(0.645, 1.117, 0)],
			["O", Vector3(0.645, -1.117, 0)], ["Ca", Vector3(2.77, 0, 0)]],
		"bonds": [[0, 1], [0, 2], [0, 3], [4, 2, "dashed"], [4, 3, "dashed"]],
		"about": "Chalk is a CRYSTAL too. Each unit is a calcium atom next to a carbonate group: one carbon atom in the middle of three oxygen atoms, in a FLAT triangle. The dashed lines show the electric pull that holds the calcium to the carbonate group.",
	},
}

var inventory: Dictionary = {}
var abilities: Dictionary = {}
var potions: Array = []          # potion ids in the tool pouch
var selected_potion := ""
var completed: Array = []
var flags: Dictionary = {}       # e.g. "fire": number of fires put out
var visited: Dictionary = {}     # room names the player has been in
var checkpoint: Vector3 = Vector3.ZERO
var ui_open := false
var start_time_msec := 0
var stats := {"tries": 0, "first_try": 0, "throws": 0}


func _ready() -> void:
	_setup_input()
	_setup_font()


## Web builds have no system fonts, so bundle one that has subscripts (H₂O),
## plus a fallback with arrows and symbols (→ ✓ ✗ ★).
func _setup_font() -> void:
	var main_font: FontFile = load("res://assets/fonts/NotoSans.ttf")
	var symbols: FontFile = load("res://assets/fonts/DejaVuSans.ttf")
	if main_font and symbols:
		main_font.fallbacks = [symbols]
		ThemeDB.fallback_font = main_font


func reset() -> void:
	inventory.clear()
	abilities.clear()
	potions.clear()
	selected_potion = ""
	completed.clear()
	flags.clear()
	visited.clear()
	ui_open = false
	stats = {"tries": 0, "first_try": 0, "throws": 0}
	start_time_msec = Time.get_ticks_msec()
	inventory_changed.emit()


func add_item(key: String, amount := 1) -> void:
	if key == "":
		return
	inventory[key] = int(inventory.get(key, 0)) + amount
	if inventory[key] <= 0:
		inventory.erase(key)
	inventory_changed.emit()


func has_item(key: String) -> bool:
	return int(inventory.get(key, 0)) > 0


func has_ability(a: String) -> bool:
	return abilities.get(a, false)


func unlock(a: String) -> void:
	abilities[a] = true
	inventory_changed.emit()


func add_potion(id: String) -> void:
	if id == "" or id in potions:
		return
	potions.append(id)
	potions.sort_custom(func(a, b): return POTION_ORDER.find(a) < POTION_ORDER.find(b))
	selected_potion = id
	inventory_changed.emit()


func select_potion(id: String) -> void:
	if id in potions:
		selected_potion = id
		inventory_changed.emit()


func add_flag(name: String) -> void:
	flags[name] = int(flags.get(name, 0)) + 1
	inventory_changed.emit()


func item_name(key: String) -> String:
	return ITEMS[key]["name"] if ITEMS.has(key) else key


func item_formula(key: String) -> String:
	return ITEMS[key]["formula"] if ITEMS.has(key) else key


## "CH3COOH" -> {"C": 2, "H": 4, "O": 2};  "Ba(OH)2" -> {"Ba": 1, "O": 2, "H": 2}
func parse_formula(formula: String) -> Dictionary:
	var stack: Array = [{}]
	var i := 0
	while i < formula.length():
		var ch := formula[i]
		if ch == "(":
			stack.append({})
			i += 1
		elif ch == ")" and stack.size() > 1:
			var n := _number_at(formula, i + 1)
			i = n[1]
			var group: Dictionary = stack.pop_back()
			for el in group:
				stack[-1][el] = int(stack[-1].get(el, 0)) + group[el] * n[0]
		elif ch >= "A" and ch <= "Z":
			var el := ch
			i += 1
			while i < formula.length() and formula[i] >= "a" and formula[i] <= "z":
				el += formula[i]
				i += 1
			var n := _number_at(formula, i)
			i = n[1]
			stack[-1][el] = int(stack[-1].get(el, 0)) + n[0]
		else:
			i += 1
	return stack[0]


## The number written at position i (1 if there is none) and the position after it.
func _number_at(s: String, i: int) -> Array:
	var digits := ""
	while i < s.length() and s[i] >= "0" and s[i] <= "9":
		digits += s[i]
		i += 1
	return [1 if digits == "" else int(digits), i]


## Total atoms of each element for one side of an equation (species are formulas).
func side_atoms(species: Array, coeffs: Array) -> Dictionary:
	var total := {}
	for i in species.size():
		var f := parse_formula(species[i])
		for el in f:
			total[el] = int(total.get(el, 0)) + f[el] * int(coeffs[i])
	return total


## Formula shown in the equation for a reactant/product key.
func species_formula(key: String) -> String:
	return item_formula(key) if ITEMS.has(key) else key


## "H2O" -> "H₂O" for display.
static func pretty(formula: String) -> String:
	var subs := "₀₁₂₃₄₅₆₇₈₉"
	var out := ""
	for ch in formula:
		out += subs[int(ch)] if ch >= "0" and ch <= "9" else ch
	return out


func reaction_by_id(id: String) -> Dictionary:
	for r in REACTIONS:
		if r["id"] == id:
			return r
	return {}


## Every element in a list of substances (keys or formulas): {"H": true, ...}
func elements_of(keys: Array) -> Dictionary:
	var out := {}
	for k in keys:
		for el in parse_formula(species_formula(k)):
			out[el] = true
	return out


## "nitrogen (N)", "potassium (K) and nitrogen (N)"
func element_list(els: Array) -> String:
	var parts: Array = els.map(func(el): return "%s (%s)" % [ATOMS[el]["name"].to_lower() if ATOMS.has(el) else el, el])
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, -1)) + " and " + parts[-1]


## "H₂O", "NaCH₃COO + H₂O + CO₂"
func products_text(r: Dictionary) -> String:
	return " + ".join(r["products"].map(func(k): return pretty(species_formula(k))))


func reaction_for_potion(id: String) -> Dictionary:
	for r in REACTIONS:
		if r.get("potion", "") == id:
			return r
	return {}


func elapsed_text() -> String:
	var s := int((Time.get_ticks_msec() - start_time_msec) / 1000.0)
	return "%d:%02d" % [s / 60, s % 60]


func _setup_input() -> void:
	var map := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"interact": [KEY_E, KEY_ENTER],
		"throw": [KEY_F],
		"cam_left": [KEY_Q],
		"cam_right": [KEY_R],
		"potion_1": [KEY_1],
		"potion_2": [KEY_2],
		"potion_3": [KEY_3],
		"potion_4": [KEY_4],
		"potion_5": [KEY_5],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
