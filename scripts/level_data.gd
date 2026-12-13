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
##           h o b v i m n y c s  ingredients (see GameState.PICKUP_CHARS)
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
	"#..............#.......##~~~~~~~^^.........^^^.#",
	"#..............#.......##~~~~~~~~~.............#",
	"#..............#.......##~~~~~~~~~.............#",
	"#..............,.......##~~~~~~~~~.............#",
	"#..............#.......##~~~~~~~~~.............#",
	"#..............#.......##^^~~~~~~~.............#",
	"#..............#......###^^..~~~~~.............#",
	"####,#################^^;^^..~~~~~.............#",
	"#........################^^..~~~~~.............#",
	"#........################^^~~~~~~~.............#",
	"#........################~~~~~~~~~.............#",
	"#........################~~~~~~~~~.............#",
	"#........################~~~~~~~~~.............#",
	"#........################~~~~~~~~~.............#",
	"#........################~~~~~~~~~.............#",
	"#........#######################################",
	"################################################",
]

const OBJECTS: Array[String] = [
	"................................................",
	"................................................",
	"................B............B...R......O.ZL....",
	"...............................n.............c..",
	".....................M.M.M....|..........s......",
	"..............................................Z.",
	"...............................LH.........H.....",
	"................................................",
	"................E.....B.........F...............",
	"................................y...............",
	"................E..............G.......R........",
	"................................................",
	"...........iNL..E.....I.........................",
	"............o.K.................................",
	"...................B......B.....................",
	"................................................",
	"................................................",
	"................C.....R.........D...............",
	".R..H......H..R.......o.........................",
	".N.W...............H............................",
	".......L...W...I......Y.......................N.",
	"...b...H.............L................H.........",
	"............v.N...m.............................",
	".KK.......U...G.AA...R..........................",
	"....F.................X.Q..V............W...H...",
	".KK..J..R.......................................",
	"..h.............................................",
	"......L.........................................",
	"....H...K.............................H.......N.",
	".G..............................................",
	"...P............................................",
	".......o............................K.....R...C.",
	".T....U.S.......................................",
	"................................................",
]

## Named rooms: [name, Rect2i(col, row, width, height), floor style]. First match wins.
const ROOMS := [
	["Alchemist's Workshop", Rect2i(1, 25, 8, 8), "wood"],
	["The Broken Stair", Rect2i(1, 12, 14, 5), "stone"],
	["Great Hall", Rect2i(1, 17, 14, 7), "stone"],
	["Forge", Rect2i(16, 17, 7, 7), "flat"],
	["Dark Mine", Rect2i(16, 2, 14, 14), "stone"],
	["Frozen Cistern", Rect2i(31, 2, 8, 9), "flat"],
	["Chalk Quarry", Rect2i(39, 2, 8, 14), "stone"],
	["Hall of Elements", Rect2i(21, 16, 26, 17), "flat"],
]

## Places with no light at all: [name, Rect2i]. Flares light them for a moment;
## each brazier you hit with a flare lights its corner for good.
const DARK := [
	["Dark Mine", Rect2i(16, 2, 14, 14)],
]

## Walls of polished white marble: chalk can't stick to them (the flooded end
## of the Chalk Quarry and the whole Hall of Elements)...
const SLICK := [Rect2i(39, 7, 9, 5), Rect2i(24, 16, 24, 17)]
## ...except these patches of ordinary rough stone inside SLICK: the wall under
## the quarry's high walkway and the wall under the ice dam.
const ROUGH := [Rect2i(43, 11, 3, 1), Rect2i(32, 16, 2, 2)]

## The basin that stays dry until the ice dam (D) melts.
const DRY_BASIN := Rect2i(25, 17, 9, 15)

## Flying books (moving platforms): [from, to, period (s), phase 0..1].
## Points are (column, height of the top in metres, row); columns and rows
## may be fractions.
const BOOKS := [
	[Vector3(2, 2.0, 13), Vector3(2, 6.4, 13), 6.0, 0.0],      # lift beside the first pillar
	[Vector3(4.0, 6.0, 12), Vector3(7.4, 6.0, 12), 6.0, 0.5],  # glides toward the gallery
]
