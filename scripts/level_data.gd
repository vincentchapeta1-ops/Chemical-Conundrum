class_name LevelData
extends RefCounted
## The castle, drawn as text. One character = one 2 m x 2 m cell. North is up.
##
## TERRAIN:  #  solid wall     .  floor (ground level)
##           =  raised floor, 3.1 m up (needs a double jump)
##           _  half-height ledge, 1.6 m up (one jump)
## OBJECTS:  P  player start   L  alchemy cauldron (also a checkpoint)
##           h o b v i a  ingredients (see GameState.PICKUP_CHARS)
##           F  fire wall      I  ice wall       M  iron portcullis
##           Q  riddle door    X  castle exit
##           decor: K bookcase  S bottle shelf  T table  C chest  R barrel
##                  A anvil     W weapon stand  H chandelier

const TERRAIN: Array[String] = [
	"##############################",
	"#########=======####========##",
	"#########=======####========##",
	"#########===================##",
	"#########=======####========##",
	"#########=======####========##",
	"#########=======####========##",
	"###########==#################",
	"#########============#########",
	"#########============#.....###",
	"#########============#.......#",
	"#########..................###",
	"#########............#.....###",
	"#########............#########",
	"#......##............#....__##",
	"#......##............#....__##",
	"#...........................##",
	"#......##............#......##",
	"#......##............#......##",
	"#......##............#......##",
	"##############################",
	"##############################",
]

const OBJECTS: Array[String] = [
	"..............................",
	"............C..W....K...S.....",
	"..........i...............a...",
	".................I............",
	"............L.........L.......",
	"..............o...............",
	".........A.................A..",
	"..............................",
	"..............................",
	"......................R.......",
	"...........................QX.",
	".....................M........",
	"...................R......C...",
	".........C...H......W.........",
	".T..K.................R.T.....",
	"..h..L..............S......v..",
	"........F........H............",
	"..P........L......T...........",
	".....o...K.............b......",
	".K....S..R......C...R....S.R..",
	"..............................",
	"..............................",
]

## Named rooms: [name, Rect2i(col, row, width, height), floor model]
const ROOMS := [
	["Master's Workshop", Rect2i(1, 14, 6, 6), "Floor_WoodDark"],
	["Great Hall", Rect2i(9, 8, 12, 12), "Floor_Brick"],
	["Pantry", Rect2i(21, 14, 7, 6), "Floor_WoodLight"],
	["Armory", Rect2i(9, 1, 7, 7), "Floor_UnevenBrick"],
	["Frozen Gallery", Rect2i(16, 3, 4, 1), "Floor_UnevenBrick"],
	["Forge", Rect2i(20, 1, 8, 6), "Floor_RedBrick"],
	["Gatehouse", Rect2i(21, 9, 8, 4), "Floor_Brick"],
]
