class_name LevelData
extends RefCounted
## The castle, drawn as text. One character = one 2 m x 2 m cell. North is up.
##
## TERRAIN:  #  solid wall         .  floor (ground level)
##           ,  doorway (floor, with a stone arch above)
##           ;  high doorway, 5 m up
##           =  raised floor, 2.5 m (needs a double jump)
##           ^  high ledge, 5 m
##           p  chasm (falling in sends you back)
##           ~  freezing water (freeze it into ice to cross)
## OBJECTS:  P  player start   L  alchemy cauldron
##           c chest  u cupboard  x crate  b barrel: an ingredient to search for
##              (what's inside is in STASHES below)
##           F  wall of fire   I  wall of ice    B  brazier (light it with a flare)
##           E  stone pusher: slides out of the wall next to this cell
##           M  swinging weight hanging over this cell
##           D  ice dam         V  brazier over a steam grate
##           Q  riddle door    X  castle exit
##           |  iron gate: opens when every brazier in the dark zone next to it burns
##           H  hanging lamp
##           decor: K bookcase  T table  S side table  J bed  G plant  U round rug  W long rug
##                  R barrels   C crates A workbench   Y cart  N banner
##                  O big rock  Z rocks
## Flying books are listed in BOOKS below.

const TERRAIN: Array[String] = [
	"################################################",
	"################################################",
	"################...ppppppppp..#...~~~~~........#",
	"################...ppppppppp..#...~~~~~........#",
	"################..............,...~~~~~........#",
	"################...ppppppppp..#...~~~~~........#",
	"################...ppppppppp..#...~~~~~........#",
	"################.p#############...~~~~~.~~~~~~~#",
	"################.p####.#########.#~~~~~.~~~~~~~#",
	"################.p####.########..#~~~~~.~~~~~~~#",
	"################.p####p########..#~~~~~.~~~~~~~#",
	"################.p####.#####################^###",
	"#ppppppppp^^^^^#.p####.#####################^###",
	"#ppppppppp^^^^^#..........##################^###",
	"#pppppppppppp^^#.........p.#################^###",
	"#p=pppppppppp^^#####.#######################^###",
	"#pppppppppppp^^#####,#######################^###",
	"#..............#.......##~~~~~~~^^..ppppppp^^^.#",
	"#..............#.......##~~~~~~~~~..ppppppppp..#",
	"#..............#.......##~~~~~~~~~..ppppppppp..#",
	"#..............,.......##~~~~~~~~~..ppppppppp..#",
	"#..............#.......##~~~~~~~~~.pppppppppppp#",
	"#..............#.......##^^~~~~~~~.pppppppppppp#",
	"#..............#......###^^..~~~~~.pppppppppppp#",
	"####,#################^^;^^..~~~~~.pppppppppppp#",
	"#........################^^..~~~~~.pppppppppppp#",
	"#........################^^~~~~~~~.pppppppppppp#",
	"#........################~~~~~~~~~.pppppppppppp#",
	"#........################~~~~~~~~~.pppppppppppp#",
	"#........################~~~~~~~~~.pppppppppppp#",
	"#........################~~~~~~~~~.pppppppppppp#",
	"#........################~~~~~~~~~.pppppppppppp#",
	"#........#######################################",
	"################################################",
]

const OBJECTS: Array[String] = [
	"................................................",
	"................................................",
	"................B............B..xR......O.ZLb...",
	"...............................c..............c.",
	".....................M.M.M....|.................",
	"........................................x.....Z.",
	"...............................LH.........H...u.",
	".................................b..............",
	"................E.....B.........F...............",
	"...............................u................",
	"................E..............G.......R........",
	"................................................",
	"...........cNLb.E.....I.........................",
	"............x.K.................................",
	"...................B......B.....................",
	"..............u.................................",
	"................................................",
	"................C.u...R.........D...............",
	"....H......H..x.......b.........................",
	".N.W...............H............................",
	".......L...W...I......Y.......................N.",
	".c.....H.............L................H.........",
	"..............N.c...............................",
	".KK...u.RbU.R.G.AA.x.R..........................",
	"....F.................X.Q..V................H...",
	".KK..J.bR.......................................",
	"................................................",
	".c....L.........................................",
	"....H...K.............................H.........",
	".G..............................................",
	"...P....u.......................................",
	"................................................",
	".T..x.U.S.......................................",
	"................................................",
]

## What's hidden in each chest, cupboard, crate and barrel (c u x b above):
## cell -> [substance (a GameState.ITEMS key)] or [substance, the wall it
## stands against]. Each brewing room has its reaction's reactants and its
## decoys (see GameState.REACTIONS), so there's always more than you need.
const STASHES := {
	# Alchemist's Workshop: water
	Vector2i(1, 27): ["H2"], Vector2i(4, 32): ["O2"], Vector2i(8, 30): ["N2"], Vector2i(7, 25): ["CO2"],
	# Great Hall: fizz
	Vector2i(6, 23): ["NaHCO3"], Vector2i(9, 23): ["CH3COOH"], Vector2i(1, 21): ["KNO3"], Vector2i(14, 18): ["NaCl"],
	# The Broken Stair's gallery: heat
	Vector2i(12, 13): ["Fe"], Vector2i(14, 15): ["O2"], Vector2i(11, 12): ["Cu"], Vector2i(14, 12): ["S"],
	# Forge: flare
	Vector2i(18, 17): ["Mg"], Vector2i(22, 18): ["O2"], Vector2i(19, 23): ["C"], Vector2i(16, 22): ["Zn"],
	# Frozen Cistern: frost (the Ba(OH)2 is in the storeroom behind the fire)
	Vector2i(31, 9): ["Ba(OH)2", Vector2i(-1, 0)], Vector2i(32, 2): ["NH4Cl"], Vector2i(33, 7): ["NaOH"], Vector2i(31, 3): ["CuSO4"],
	# Chalk Quarry: stone
	Vector2i(40, 5): ["CaCl2"], Vector2i(44, 2): ["Na2CO3"], Vector2i(46, 6): ["K2CO3"], Vector2i(46, 3): ["MgSO4"],
}

## The reaction each room's cauldron makes.
const CAULDRONS := {
	"Alchemist's Workshop": "water",
	"Great Hall": "fizz",
	"The Broken Stair": "heat",
	"Forge": "flare",
	"Frozen Cistern": "frost",
	"Chalk Quarry": "stone",
}

## Named rooms: [name, Rect2i(col, row, width, height), floor style]. First match wins.
const ROOMS := [
	["Alchemist's Workshop", Rect2i(1, 25, 8, 8), "wood"],
	["The Broken Stair", Rect2i(1, 12, 14, 5), "stone"],
	["Great Hall", Rect2i(1, 17, 14, 7), "stone"],
	["Forge", Rect2i(16, 17, 7, 7), "flat"],
	["Dark Mine", Rect2i(16, 2, 14, 14), "stone"],
	["Frozen Cistern", Rect2i(31, 2, 8, 9), "flat"],
	["Chalk Quarry", Rect2i(39, 2, 8, 14), "stone"],
	["The Ember Steps", Rect2i(36, 17, 11, 15), "flat"],
	["Hall of Elements", Rect2i(21, 16, 26, 17), "flat"],
]

## Places with no light at all: [name, Rect2i]. Flares light them for a moment;
## each brazier you hit with a flare lights its corner for good.
const DARK := [
	["Dark Mine", Rect2i(16, 2, 14, 14)],
]

## Walls of polished white marble: chalk can't stick to them (the flooded end
## of the Chalk Quarry, and the whole Hall of Elements with the Ember Steps,
## where a chalk ledge would let you climb around the burning stones)...
const SLICK := [Rect2i(39, 7, 9, 5), Rect2i(24, 16, 24, 17)]
## ...except these patches of ordinary rough stone inside SLICK: the wall under
## the quarry's high walkway and the wall under the ice dam.
const ROUGH := [Rect2i(43, 11, 3, 1), Rect2i(32, 16, 2, 2)]

## The basin that stays dry until the ice dam (D) melts.
const DRY_BASIN := Rect2i(25, 17, 9, 15)

## The Ember Steps, the first part of the Hall of Elements: you come down off
## the quarry walkway onto a little floor (cols 45-46), and a pit of embers
## lies between you and the strip of floor along the basin (cols 34-35) where
## the rest of the hall's puzzle starts. Round stone pillars cross the pit:
## [middle of the top (column, height in metres, row), burning?]. A burning
## one throws you off: put it out with water first. Each is 2.6 m across
## (FireStep.SIZE) with about 5.9 m of embers before the next: a double jump
## from any side, with a metre or so to spare if you jump again near the top
## of the first jump. They're far enough from each other that you can't jump
## past one (see the tests): every burning stone has to be put out on the way.
const FIRE_STEPS := [
	[Vector3(45.0, 0.0, 24.125), true],
	[Vector3(41.625, 0.0, 26.75), true],
	[Vector3(37.375, 0.0, 27.0), true],
]
## The floor on the far side, along the basin (you're across once you stand here).
const EMBER_LANDING := Rect2i(34, 17, 2, 15)
## The glowing embers at the bottom of that pit (two rectangles that don't overlap).
const EMBER_PIT := [Rect2i(36, 17, 9, 4), Rect2i(35, 21, 12, 11)]

## Flying books (moving platforms): [from, to, period (s), phase 0..1].
## Points are (column, height of the top in metres, row); columns and rows
## may be fractions.
const BOOKS := [
	[Vector3(2, 2.0, 13), Vector3(2, 6.4, 13), 6.0, 0.0],      # lift beside the first pillar
	[Vector3(4.0, 6.0, 12), Vector3(7.4, 6.0, 12), 6.0, 0.5],  # glides toward the gallery
]
