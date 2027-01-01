class_name Defs
## The "dictionary" of the world: every kind of ground, biome and object.

const SIZE := 1024   ## world is SIZE x SIZE tiles
const TILE := 32     ## pixels per tile

# Ground ids. The order matches the pictures in art/ground.png.
enum G { DEEP, SHALLOW, BEACH, GRASS, FOREST, ELF, ROCK, CLIFF, SNOW, ICE, DESERT, MUD, BOG, ASH, LAVA,
	ROAD, COBBLE, PLANK, FIELD, WOODFLOOR, STONEFLOOR, WALL, CLIFF_FACE, RUG }

const GROUND_SOLID: Array[int] = [G.DEEP, G.SHALLOW, G.CLIFF, G.LAVA, G.WALL]
const GROUND_COLOR := ["1c4568", "3a7ea3", "dcc48e", "5f9142", "3e6130", "3a8069", "7f7c75", "5c5a55", "e8f0f6", "a9d2e4",
	"dcb26c", "4c5032", "35493a", "453f3b", "e0601c", "a5855a", "a09a8e", "93693f", "6b4a2c", "93693f", "93969b", "7a3a2c", "5c5a55", "7e3841"]

enum B { OCEAN, PLAINS, FOREST, ELF, MOUNTAIN, FROZEN, DESERT, SWAMP, ASH, LAKE }
const BIOME_NAME := ["The Coast", "Green Vale", "Temperate Forest", "Elf Forest", "The Mountains", "Frozen North",
	"The Desert", "The Swamp", "The Ashlands", "The Lake"]

## Objects. Keys: r = solid radius in pixels, hw/hh = solid half-width/height for boxy things,
## sway = bends in the wind, light = glow [colour, radius], tree = fades when you walk behind it,
## fix = sits exactly on its tile (no natural jitter), foot = pixels from picture bottom to where it touches ground.
static var OBJ: Array[Dictionary] = [
	{n = ""},
	{n = "oak", r = 9, sway = 1, tree = 1}, {n = "oak2", r = 8, sway = 1, tree = 1}, {n = "maple", r = 8, sway = 1, tree = 1},
	{n = "birch", r = 6, sway = 1, tree = 1}, {n = "willow", r = 9, sway = 1, tree = 1},
	{n = "silverwood", r = 10, sway = 1, tree = 1, light = ["5fe0d0", 90]}, {n = "pine", r = 7, sway = 1, tree = 1},
	{n = "snowpine", r = 7, sway = 1, tree = 1}, {n = "palm", r = 6, sway = 1, tree = 1}, {n = "cactus", r = 8},
	{n = "deadtree", r = 7, tree = 1}, {n = "charred", r = 7, tree = 1}, {n = "mangrove", r = 14, sway = 1, tree = 1},
	{n = "bush", r = 8, sway = 1}, {n = "berrybush", r = 8, sway = 1}, {n = "elfbush", r = 8, sway = 1}, {n = "snowbush", r = 8},
	{n = "scrub", sway = 1}, {n = "flowers_red", sway = 1}, {n = "flowers_blue", sway = 1}, {n = "flowers_white", sway = 1},
	{n = "flowers_elf", sway = 1}, {n = "frostbloom"}, {n = "tallgrass", sway = 1}, {n = "fern", sway = 1}, {n = "drygrass", sway = 1},
	{n = "ashgrass", sway = 1}, {n = "reeds", sway = 1}, {n = "wheat", sway = 1, fix = 1}, {n = "cabbage", fix = 1}, {n = "mushroom"},
	{n = "glowcap", light = ["4fd0e0", 70]}, {n = "lilypad"}, {n = "rock", r = 7}, {n = "boulder", r = 15}, {n = "snowrock", r = 13},
	{n = "sandstone", r = 15}, {n = "ashrock", r = 14}, {n = "icecrystal", r = 10, light = ["7fc8ff", 60]},
	{n = "obsidian", r = 10, light = ["8a60d0", 50]}, {n = "bones"}, {n = "stump", r = 8}, {n = "vent", light = ["ff7020", 80]},
	{n = "fence", hw = 16, hh = 4, fix = 1}, {n = "fencev", hw = 3, hh = 16, fix = 1}, {n = "lamp", r = 4, light = ["ffcf7a", 150], fix = 1},
	{n = "sign", r = 4, fix = 1}, {n = "well", hw = 16, hh = 6, fix = 1}, {n = "barrel", r = 10}, {n = "crate", r = 12},
	{n = "stall_red", hw = 30, hh = 7, fix = 1}, {n = "stall_blue", hw = 30, hh = 7, fix = 1}, {n = "hay", r = 13},
	{n = "standingstone", r = 12, light = ["60e0c8", 70], fix = 1}, {n = "pillar", r = 12, fix = 1}, {n = "pillar_broken", r = 12, fix = 1},
	{n = "ruinwall", hw = 16, hh = 5, fix = 1}, {n = "mine", hw = 40, hh = 14, fix = 1, foot = 3}, {n = "tent", hw = 30, hh = 10, fix = 1},
	{n = "campfire", r = 12, light = ["ff9a40", 190], fix = 1}, {n = "fountain", hw = 36, hh = 14, fix = 1}, {n = "bench", hw = 18, hh = 3, fix = 1},
	{n = "boat", fix = 1}, {n = "grave", r = 8, fix = 1},
	{n = "bed", hw = 13, hh = 18, fix = 1, foot = 2}, {n = "table", hw = 22, hh = 7, fix = 1}, {n = "chair", fix = 1},
	{n = "counter", hw = 16, hh = 8, fix = 1, foot = 2}, {n = "bookshelf", hw = 16, hh = 5, fix = 1}, {n = "anvil", r = 10, fix = 1},
	{n = "forge", hw = 29, hh = 10, fix = 1, light = ["ff8a30", 170]}, {n = "hearth", hw = 21, hh = 8, fix = 1, light = ["ff9a40", 200]},
	{n = "chest", r = 11, fix = 1},
]
static var _ids := {}

static func obj_id(name: String) -> int:
	if _ids.is_empty():
		for i in OBJ.size(): _ids[OBJ[i].n] = i
	assert(_ids.has(name), "Unknown object " + name)
	return _ids[name]
