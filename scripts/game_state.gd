extends Node
## Global game state (autoload "GameState"): inventory, abilities, chemistry content.
##
## All chemistry content lives in this file so a teacher can edit facts,
## questions and reactions without touching the game code.
## Standards: California NGSS MS-PS1-1, MS-PS1-2, MS-PS1-5, MS-PS1-6.

signal inventory_changed
signal toast(text: String)

# ------------------------------------------------------------------ Substances
## "formula" is used for atom counting; "kind" chooses the pickup model.
const ITEMS := {
	"H2": {"name": "Hydrogen gas", "formula": "H2", "kind": "flask", "color": Color(0.55, 0.8, 1.0),
		"fact": "Hydrogen gas is made of molecules with 2 hydrogen atoms bonded together: H₂."},
	"O2": {"name": "Oxygen gas", "formula": "O2", "kind": "flask", "color": Color(1.0, 0.45, 0.45),
		"fact": "Oxygen gas is made of molecules with 2 oxygen atoms: O₂. About 21% of air is oxygen."},
	"NaHCO3": {"name": "Baking soda", "formula": "NaHCO3", "kind": "sack", "color": Color(0.95, 0.95, 0.9),
		"fact": "Baking soda (sodium bicarbonate) is a white powder. Each unit has 1 Na, 1 H, 1 C and 3 O atoms."},
	"CH3COOH": {"name": "Vinegar", "formula": "CH3COOH", "kind": "flask", "color": Color(0.95, 0.85, 0.45),
		"fact": "Vinegar is mostly water plus acetic acid, CH₃COOH. It smells sour and has a low pH."},
	"Fe": {"name": "Iron filings", "formula": "Fe", "kind": "sack", "color": Color(0.5, 0.5, 0.55),
		"fact": "Iron (Fe) is an element, made of only one kind of atom. Iron filings are tiny bits of iron metal."},
	"Al": {"name": "Aluminum powder", "formula": "Al", "kind": "sack", "color": Color(0.85, 0.88, 0.95),
		"fact": "Aluminum (Al) is a light, shiny metal. It is a pure element."},
	# Products
	"H2O": {"name": "Water", "formula": "H2O", "kind": "flask", "color": Color(0.3, 0.6, 1.0),
		"fact": "Each water molecule has 2 hydrogen atoms bonded to 1 oxygen atom."},
	"heat_pack": {"name": "Heat pack", "formula": "Fe2O3", "kind": "sack", "color": Color(1.0, 0.55, 0.25),
		"fact": "A heat pack is iron reacting with oxygen. The reaction releases thermal energy for a long time."},
	"Fe2O3": {"name": "Rust (iron oxide)", "formula": "Fe2O3", "kind": "sack", "color": Color(0.7, 0.3, 0.15),
		"fact": "Rust is iron oxide, Fe₂O₃. It is a new substance, with different properties than iron metal."},
	"molten_iron": {"name": "Molten iron", "formula": "Fe", "kind": "flask", "color": Color(1.0, 0.55, 0.1),
		"fact": "Thermite makes iron so hot (about 2,500 °C) that it melts!"},
}

# ------------------------------------------------------------------ Reactions
## Each reaction runs a list of lab "stages":
##   model   – MS-PS1-1  build one molecule of `model_target` from atoms
##   balance – MS-PS1-5  conserve atoms by choosing coefficients
##   observe – MS-PS1-2  multiple-choice evidence question(s)
##   energy  – MS-PS1-6  read the thermometer: released or absorbed?
const REACTIONS := [
	{
		"id": "water", "title": "Making water", "type": "Synthesis",
		"reactants": ["H2", "O2"], "products": ["H2O"], "answer": [2, 1, 2],
		"stages": ["model", "balance", "energy"],
		"model_target": "H2O",
		"temp": [20, 95],
		"gives": "H2O",
		"fact": "Two substances combined into one new substance. Hydrogen burns in oxygen to make water and releases lots of energy. Some rockets use this reaction!",
	},
	{
		"id": "fizz", "title": "Baking soda + vinegar", "type": "Gas-forming",
		"reactants": ["NaHCO3", "CH3COOH"], "products": ["NaCH3COO", "H2O", "CO2"], "answer": [1, 1, 1, 1, 1],
		"stages": ["observe", "balance", "energy"],
		"questions": ["fizz_evidence", "fizz_mass"],
		"temp": [20, 14],
		"gives": "", "ability": "double_jump",
		"fact": "The bubbles are a NEW substance: carbon dioxide gas (CO₂). The reaction also absorbs thermal energy, so the mixture gets colder. Your boots now store the fizz, so you can DOUBLE JUMP!",
	},
	{
		"id": "warmer", "title": "Heat pack (rusting iron)", "type": "Synthesis (oxidation)",
		"reactants": ["Fe", "O2"], "products": ["Fe2O3"], "answer": [4, 3, 2],
		"stages": ["model", "balance", "energy"],
		"model_target": "Fe2O3",
		"temp": [20, 55],
		"gives": "heat_pack",
		"fact": "Iron combines with oxygen to make rust. Rusting usually happens slowly. Fine iron filings rust quickly, so they release thermal energy fast. Real hand warmers work exactly like this!",
	},
	{
		"id": "thermite", "title": "Thermite", "type": "Single replacement",
		"reactants": ["Fe2O3", "Al"], "products": ["Al2O3", "Fe"], "answer": [1, 2, 1, 2],
		"stages": ["observe", "balance", "energy"],
		"questions": ["thermite_evidence"],
		"temp": [20, 2500],
		"gives": "molten_iron",
		"fact": "Aluminum takes the oxygen away from the iron. So much thermal energy is released that the iron melts. Thermite is used to weld railroad tracks together.",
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
	"thermite_evidence": {
		"standard": "MS-PS1-2",
		"q": "Rust is a red-brown powder. Aluminum is a silver powder. After they react, there is glowing liquid metal and a white powder. What does this show?",
		"choices": ["New substances formed, because the properties changed",
			"Nothing new formed. The powders just mixed",
			"The rust melted, but it is still rust",
			"The aluminum changed color, but it is still aluminum"],
		"explain": "The products (iron and aluminum oxide) have different properties than the reactants (rust and aluminum). That is evidence of a chemical reaction.",
	},
}

## The riddle door (MS-PS1-2): chemical or physical change?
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
]
const RIDDLE_COUNT := 4

# ------------------------------------------------------------------ Gates
const GATES := {
	"F": {"name": "Wall of fire", "needs": "H2O", "returns": "",
		"locked": "Magical fire blocks the doorway. What puts out fire? Maybe you can MAKE some...",
		"opened": "The water absorbs thermal energy from the flames. The fire is out!"},
	"I": {"name": "Wall of ice", "needs": "heat_pack", "returns": "Fe2O3",
		"locked": "A thick wall of ice. You need something that releases thermal energy, like a heat pack...",
		"opened": "Thermal energy flows from the warm heat pack into the cold ice, and the ice melts! The used pack is full of rust (Fe₂O₃). You kept it."},
	"M": {"name": "Iron portcullis", "needs": "molten_iron", "returns": "",
		"locked": "A heavy iron gate. Something extremely hot could melt right through it...",
		"opened": "The white-hot molten iron melts through the gate's bars!"},
}

const PICKUP_CHARS := {"h": "H2", "o": "O2", "b": "NaHCO3", "v": "CH3COOH", "i": "Fe", "a": "Al"}

## Atom colors (CPK convention) and names for the molecule builder.
const ATOMS := {
	"H": {"name": "Hydrogen", "color": Color(0.95, 0.95, 0.95)},
	"O": {"name": "Oxygen", "color": Color(0.9, 0.15, 0.15)},
	"C": {"name": "Carbon", "color": Color(0.25, 0.25, 0.25)},
	"Na": {"name": "Sodium", "color": Color(0.67, 0.36, 0.95)},
	"Fe": {"name": "Iron", "color": Color(0.88, 0.4, 0.2)},
	"Al": {"name": "Aluminum", "color": Color(0.75, 0.65, 0.65)},
}

var inventory: Dictionary = {}
var abilities: Dictionary = {}
var completed: Array = []
var checkpoint: Vector3 = Vector3.ZERO
var ui_open := false
var start_time_msec := 0
var character := "female"
var stats := {"tries": 0, "first_try": 0}

var _formula_re := RegEx.new()


func _ready() -> void:
	_formula_re.compile("([A-Z][a-z]?)(\\d*)")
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
	completed.clear()
	ui_open = false
	stats = {"tries": 0, "first_try": 0}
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


func item_name(key: String) -> String:
	return ITEMS[key]["name"] if ITEMS.has(key) else key


func item_formula(key: String) -> String:
	return ITEMS[key]["formula"] if ITEMS.has(key) else key


## "CH3COOH" -> {"C": 2, "H": 4, "O": 2}
func parse_formula(formula: String) -> Dictionary:
	var counts := {}
	for m in _formula_re.search_all(formula):
		var el := m.get_string(1)
		var n := 1 if m.get_string(2) == "" else int(m.get_string(2))
		counts[el] = int(counts.get(el, 0)) + n
	return counts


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


func find_reaction(selected: Array) -> Dictionary:
	var sel := selected.duplicate()
	sel.sort()
	for r in REACTIONS:
		var re: Array = r["reactants"].duplicate()
		re.sort()
		if re == sel:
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
		"cam_left": [KEY_Q],
		"cam_right": [KEY_R],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
