extends SceneTree
## Builds the whole world and writes data/world.dat, data/world.json and data/map.png.
## Run: godot --headless --path . -s tools/bake_world.gd
## Change SEED, the region centres, roads or the town plan here, then re-run.

const G := Defs.G
const B := Defs.B
const N := Defs.SIZE
const SEED := 4207
const TOWN := Vector2i(480, 505)
const LAKE := Vector2(452, 428)

# Region centres: [biome, x, y]. Each spot of land belongs to its nearest centre (with wobbly borders).
const CENTRES := [[B.FROZEN, 300, 120], [B.FROZEN, 480, 100], [B.FROZEN, 650, 110], [B.FROZEN, 850, 130],
	[B.MOUNTAIN, 700, 300], [B.MOUNTAIN, 560, 275], [B.MOUNTAIN, 840, 310], [B.MOUNTAIN, 390, 260],
	[B.ELF, 190, 370], [B.ELF, 260, 300], [B.ELF, 170, 500], [B.PLAINS, 430, 500], [B.PLAINS, 530, 560], [B.PLAINS, 420, 390], [B.PLAINS, 330, 520],
	[B.FOREST, 620, 460], [B.FOREST, 360, 650], [B.FOREST, 480, 740], [B.FOREST, 590, 620], [B.SWAMP, 240, 780], [B.SWAMP, 190, 670], [B.SWAMP, 340, 860],
	[B.DESERT, 720, 800], [B.DESERT, 610, 890], [B.DESERT, 850, 780], [B.DESERT, 760, 690], [B.ASH, 860, 540], [B.ASH, 770, 500], [B.ASH, 890, 430]]
const RIVERS := [
	[[640, 245], [585, 320], [520, 370], [455, 428]],
	[[440, 440], [402, 478], [372, 560], [330, 650], [270, 750], [215, 860], [200, 1023]],
	[[790, 360], [700, 410], [652, 510], [660, 620], [570, 760], [520, 860], [480, 1023]]]
const ROADS := [
	[[480, 505], [520, 506], [575, 498], [640, 515], [715, 520], [800, 548], [868, 556]],
	[[480, 505], [480, 545], [505, 605], [560, 680], [640, 735], [715, 795], [830, 800], [905, 830]],
	[[480, 505], [445, 506], [390, 498], [325, 472], [250, 430], [185, 395]],
	[[390, 498], [350, 590], [310, 690], [240, 775]],
	[[540, 503], [560, 440], [600, 370], [645, 300], [618, 215], [600, 125], [470, 110], [325, 120]]]

var ground := PackedByteArray()
var obj := PackedByteArray()
var biome := PackedByteArray()
var reserved := PackedByteArray()   # 1 = keep wild plants off, 2 = small plants only
var buildings: Array = []
var signs: Array = []
var places: Array = []
var rng := RandomNumberGenerator.new()

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	rng.seed = SEED
	for a: PackedByteArray in [ground, obj, biome, reserved]: a.resize(N * N)
	_land(); _rivers(); _shores(); _roads(); _town(); _landmarks(); _scatter()
	DirAccess.make_dir_recursive_absolute("res://data")
	var f := FileAccess.open_compressed("res://data/world.dat", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	for a: PackedByteArray in [ground, obj, biome]: f.store_buffer(a)
	f.close()
	var j := FileAccess.open("res://data/world.json", FileAccess.WRITE)
	j.store_string(JSON.stringify({seed = SEED, spawn = [TOWN.x, TOWN.y + 5], town = {name = "Avelmere", x = TOWN.x - 34, y = TOWN.y - 22, w = 68, h = 50},
		buildings = buildings, signs = signs, places = places}, " "))
	j.close(); _map_image()
	print("World baked in %.1fs: %d buildings, %d places" % [(Time.get_ticks_msec() - t0) / 1000.0, buildings.size(), places.size()])
	quit()

func noise(s: int, freq: float, oct := 3) -> FastNoiseLite:
	var n := FastNoiseLite.new(); n.seed = SEED + s; n.frequency = freq; n.fractal_octaves = oct
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; return n
func inside(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < N and y < N
func setg(x: int, y: int, g: int) -> void:
	if inside(x, y): ground[y * N + x] = g
func getg(x: int, y: int) -> int: return ground[y * N + x] if inside(x, y) else G.DEEP
func put(x: int, y: int, name: String) -> void:
	if inside(x, y): obj[y * N + x] = Defs.obj_id(name); reserved[y * N + x] = 1
func is_water(g: int) -> bool: return g == G.DEEP or g == G.SHALLOW

func _land() -> void:
	var coast := noise(1, 0.006, 5); var wx := noise(2, 0.009, 4); var wy := noise(3, 0.009, 4)
	var ridge := noise(4, 0.022, 3); var patch := noise(5, 0.03, 3); var lake := noise(6, 0.03, 3)
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	for y in N:
		for x in N:
			var i := y * N + x
			var ex := absf(x - 511.5) / 512.0; var ey := absf(y - 511.5) / 512.0
			var edge := pow(pow(ex, 4) + pow(ey, 4), 0.25) + coast.get_noise_2d(x, y) * 0.16
			if edge > 0.89:
				ground[i] = G.DEEP; biome[i] = B.OCEAN; continue
			var px := x + wx.get_noise_2d(x, y) * 62.0; var py := y + wy.get_noise_2d(x, y) * 62.0
			var best := 1e12; var b := 0
			for c: Array in CENTRES:
				var d: float = (px - c[1]) * (px - c[1]) + (py - c[2]) * (py - c[2])
				if d < best: best = d; b = c[0]
			var p := patch.get_noise_2d(x, y); var g := G.GRASS
			match b:
				B.FOREST: g = G.FOREST if p > -0.25 else G.GRASS
				B.PLAINS: g = G.FOREST if p > 0.38 else G.GRASS
				B.ELF: g = G.ELF if p > -0.42 else G.GRASS
				B.MOUNTAIN:
					g = G.ROCK if p > -0.3 else G.GRASS
					if y < 235 and p > 0.0: g = G.SNOW
					if ridge.get_noise_2d(x, y) > 0.3: g = G.CLIFF
				B.FROZEN: g = G.ICE if p < -0.36 else (G.ROCK if p > 0.5 else G.SNOW)
				B.DESERT: g = G.DESERT if p > -0.5 else G.ROCK
				B.SWAMP: g = G.BOG if p < -0.12 else (G.FOREST if p > 0.35 else G.MUD)
				B.ASH: g = G.LAVA if p < -0.42 else (G.ROCK if p > 0.52 else G.ASH)
			if b == B.ASH and ridge.get_noise_2d(x + 900, y) > 0.55: g = G.CLIFF
			var ld := Vector2(x, y).distance_to(LAKE) + lake.get_noise_2d(x, y) * 18.0
			if ld < 42.0: g = G.DEEP if ld < 34.0 else G.SHALLOW; b = B.LAKE
			ground[i] = g; biome[i] = b

## Walks along a list of points with a natural wiggle and calls fn(x, y, distance_from_middle) for tiles within radius.
func _stroke(pts: Array, radius: float, wiggle: float, s: int, fn: Callable) -> void:
	var w := noise(s, 0.02, 2); var d := 0.0
	for k in pts.size() - 1:
		var a := Vector2(pts[k][0], pts[k][1]); var b := Vector2(pts[k + 1][0], pts[k + 1][1]); var L := a.distance_to(b); var nrm := (b - a).normalized().orthogonal()
		var t := 0.0
		while t <= L:
			var fade := minf(1.0, minf(t, L - t) / 25.0)
			var c := a.lerp(b, t / L) + nrm * w.get_noise_1d(d + t) * wiggle * fade
			var r := int(ceil(radius))
			for oy in range(-r, r + 1):
				for ox in range(-r, r + 1):
					var q := Vector2i((c + Vector2(ox, oy)).round()); var dd := c.distance_to(q)
					if dd <= radius and inside(q.x, q.y): fn.call(q.x, q.y, dd)
			t += 0.5
		d += L

func _rivers() -> void:
	for k in RIVERS.size():
		_stroke(RIVERS[k], 3.2, 26.0, 20 + k, func(x: int, y: int, d: float) -> void:
			if d < 1.5: setg(x, y, G.DEEP)
			elif getg(x, y) != G.DEEP: setg(x, y, G.SHALLOW))

func _shores() -> void:   # spread out from the sea: shallows first, then a beach
	var dist := PackedByteArray(); dist.resize(N * N); dist.fill(99)
	var land: Array[int] = []; var sea: Array[int] = []
	for y in range(1, N - 1):
		for x in range(1, N - 1):
			var i := y * N + x
			var here := biome[i] == B.OCEAN
			for o: int in [1, -1, N, -N]:
				if (biome[i + o] == B.OCEAN) != here: dist[i] = 1; (sea if here else land).append(i); break
	for q: Array[int] in [land, sea]:
		var h := 0
		while h < q.size():
			var i := q[h]; h += 1
			if dist[i] >= 5: continue
			for o: int in [1, -1, N, -N]:
				var j := i + o
				if j >= N and j < N * N - N and dist[j] == 99 and (biome[j] == B.OCEAN) == (biome[i] == B.OCEAN): dist[j] = dist[i] + 1; q.append(j)
	for i in N * N:
		if dist[i] > 5: continue
		if biome[i] == B.OCEAN:
			if dist[i] <= 4: ground[i] = G.SHALLOW
		elif not is_water(ground[i]) and dist[i] <= 4 and biome[i] not in [B.FROZEN, B.ASH, B.SWAMP]: ground[i] = G.BEACH

func _roads() -> void:
	for k in ROADS.size():
		_stroke(ROADS[k], 1.6, 14.0, 40 + k, func(x: int, y: int, _d: float) -> void:
			var g := getg(x, y); reserved[y * N + x] = 1
			setg(x, y, G.PLANK if is_water(g) or g == G.BOG or g == G.PLANK or g == G.LAVA else G.ROAD))
		_stroke(ROADS[k], 3.0, 14.0, 40 + k, func(x: int, y: int, _d: float) -> void:
			if getg(x, y) in [G.CLIFF, G.LAVA]: setg(x, y, G.ROCK if biome[y * N + x] != B.ASH else G.ASH))

func area(x: int, y: int, w: int, h: int, g: int) -> void:
	for j in h:
		for i in w: setg(x + i, y + j, g); reserved[(y + j) * N + x + i] = 1
func clear(x: int, y: int, w: int, h: int) -> void:
	for j in h:
		for i in w: obj[(y + j) * N + x + i] = 0; reserved[(y + j) * N + x + i] = 1

## A building you can walk into. items = [name, tile x inside, tile y inside]
func house(name: String, x: int, y: int, w: int, h: int, door: int, wall: String, roof: String, icon: String, items: Array, floor := G.WOODFLOOR) -> void:
	clear(x - 1, y - 2, w + 2, h + 3); area(x, y, w, h, G.WALL); area(x + 1, y + 1, w - 2, h - 2, floor)
	setg(x + door, y + h - 1, floor); setg(x + door, y + h, G.ROAD if getg(x + door, y + h) != G.COBBLE else G.COBBLE)
	for it: Array in items: put(x + it[1], y + it[2], it[0])
	buildings.append({name = name, x = x, y = y, w = w, h = h, door = door, wall = wall, roof = roof, icon = icon})
func sign_at(x: int, y: int, text: String) -> void:
	put(x, y, "sign"); signs.append({x = x, y = y, text = text})
func fence(x: int, y: int, w: int, h: int, gate: int) -> void:
	for i in w:
		put(x + i, y, "fence")
		if i != gate and i != gate + 1: put(x + i, y + h - 1, "fence")
	for j in range(1, h - 1): put(x, y + j, "fencev"); put(x + w - 1, y + j, "fencev")

func _town() -> void:
	var c := TOWN
	# firm, flat ground for the whole town
	for y in range(c.y - 20, c.y + 31):
		for x in range(c.x - 34, c.x + 35):
			if is_water(getg(x, y)) and y < c.y - 18: continue
			if getg(x, y) not in [G.ROAD]: setg(x, y, G.GRASS)
			biome[y * N + x] = B.PLAINS
	for s: Array in [[-30, -10, 60, 2], [-32, 1, 66, 3], [-28, 12, 57, 2]]: area(c.x + s[0], c.y + s[1], s[2], s[3], G.COBBLE)
	area(c.x - 1, c.y - 18, 3, 50, G.COBBLE); area(c.x - 6, c.y - 7, 13, 14, G.COBBLE)
	area(c.x - 27, c.y - 9, 2, 22, G.COBBLE); area(c.x + 27, c.y - 9, 2, 22, G.COBBLE)
	# row 1, behind the north street
	house("Fisher's Cottage", c.x - 27, c.y - 16, 7, 6, 3, "log", "thatch", "", [["bed", 1, 2], ["table", 4, 2], ["barrel", 5, 4], ["chest", 1, 4]])
	house("Town Hall", c.x - 15, c.y - 17, 11, 7, 5, "stone", "slate", "icon_hall", [["bookshelf", 1, 1], ["bookshelf", 2, 1], ["bookshelf", 8, 1], ["bookshelf", 9, 1], ["table", 5, 3], ["chair", 5, 2], ["bench", 2, 5], ["bench", 8, 5]], G.STONEFLOOR)
	house("Bank of Avelmere", c.x + 5, c.y - 16, 9, 6, 4, "stone", "green", "icon_bank", [["chest", 1, 1], ["chest", 2, 1], ["chest", 6, 1], ["chest", 7, 1], ["counter", 2, 3], ["counter", 3, 3], ["counter", 5, 3], ["counter", 6, 3], ["counter", 4, 3]], G.STONEFLOOR)
	house("Weaver's House", c.x + 18, c.y - 16, 7, 6, 2, "timber", "red", "", [["hearth", 3, 1], ["bed", 5, 2], ["table", 2, 3], ["bookshelf", 1, 1]])
	# row 2, along the main street
	house("Smithy", c.x - 23, c.y - 6, 8, 6, 5, "stone", "slate", "icon_smith", [["forge", 2, 1], ["anvil", 3, 3], ["barrel", 6, 1], ["crate", 5, 1], ["counter", 1, 4]], G.STONEFLOOR)
	house("General Store", c.x - 14, c.y - 6, 7, 6, 3, "timber", "green", "icon_store", [["bookshelf", 1, 1], ["crate", 2, 1], ["crate", 4, 1], ["barrel", 5, 1], ["counter", 2, 3], ["counter", 4, 3], ["counter", 5, 3]])
	house("The Gilded Heron Inn", c.x + 8, c.y - 6, 11, 6, 5, "timber", "red", "icon_inn", [["hearth", 5, 1], ["bed", 1, 2], ["bed", 9, 2], ["table", 3, 3], ["chair", 2, 4], ["table", 7, 3], ["chair", 8, 4], ["barrel", 1, 4], ["barrel", 9, 4]])
	house("Fletcher", c.x + 20, c.y - 6, 7, 6, 3, "log", "thatch", "icon_bow", [["table", 2, 2], ["barrel", 5, 1], ["crate", 5, 3], ["counter", 2, 4]])
	# row 3, along the south street
	house("Tanner", c.x - 24, c.y + 6, 7, 6, 3, "log", "slate", "icon_hide", [["table", 2, 2], ["barrel", 5, 1], ["barrel", 5, 2], ["chest", 1, 4]])
	house("Miller's House", c.x - 14, c.y + 6, 7, 6, 3, "timber", "thatch", "", [["hearth", 2, 1], ["bed", 5, 2], ["table", 2, 3], ["crate", 5, 4]])
	house("Herbalist", c.x + 8, c.y + 6, 7, 6, 3, "timber", "green", "icon_herb", [["bookshelf", 1, 1], ["bookshelf", 2, 1], ["table", 4, 2], ["cabbage", 5, 4], ["glowcap", 1, 4]])
	house("Stables", c.x + 17, c.y + 6, 10, 6, 4, "log", "red", "icon_horse", [["hay", 1, 1], ["hay", 2, 1], ["fencev", 3, 1], ["hay", 6, 1], ["fencev", 7, 1], ["hay", 8, 1], ["barrel", 8, 4]], G.FIELD)
	put(c.x, c.y - 3, "fountain"); put(c.x - 5, c.y - 6, "bench"); put(c.x + 5, c.y - 6, "bench"); put(c.x - 4, c.y + 5, "stall_red"); put(c.x + 4, c.y + 5, "stall_blue"); put(c.x - 20, c.y + 15, "well")
	for p: Array in [[-6, 0], [6, 0], [-2, -12], [2, -12], [-18, -8], [16, -8], [-26, 4], [26, 4], [-16, 4], [16, 4], [-2, 14], [2, 14], [-16, 14], [15, 14], [-31, 0], [32, 0], [-2, 27], [2, 27], [-6, 6], [6, 6]]: put(c.x + p[0], c.y + p[1], "lamp")
	sign_at(c.x + 2, c.y + 5, "AVELMERE\nFounded on the lake. All peaceful folk welcome.")
	sign_at(c.x + 33, c.y + 5, "EAST: the forest road, then the Ashlands. Travel armed.\nNORTH-EAST: the mountain pass, Deepdelve Mine and the frozen coast.")
	sign_at(c.x - 32, c.y + 5, "WEST: the river bridge and the Elf Forest.\nSOUTH-WEST: Gloomfen swamp. Mind your boots.")
	sign_at(c.x + 3, c.y + 29, "SOUTH: the desert road, Sunwell Oasis and Southport.")
	# farms south of town
	for fx: int in [c.x - 30, c.x - 15]:
		var crop := "wheat" if fx == c.x - 30 else "cabbage"
		area(fx, c.y + 19, 12, 9, G.FIELD); fence(fx, c.y + 18, 12, 11, 5)
		for j in range(1, 8, 2 if crop == "cabbage" else 1):
			for i in range(1, 11): put(fx + i, c.y + 19 + j, crop)
	house("Farmhouse", c.x + 8, c.y + 19, 8, 6, 3, "log", "thatch", "", [["hearth", 2, 1], ["bed", 6, 2], ["table", 4, 3], ["barrel", 1, 4]])
	fence(c.x + 19, c.y + 18, 13, 10, 5); put(c.x + 28, c.y + 20, "hay"); put(c.x + 22, c.y + 22, "hay"); put(c.x + 18, c.y + 20, "hay"); put(c.x + 17, c.y + 23, "crate")
	# dock: run north from the avenue until well into the lake
	var y := c.y - 19; var wet := 0
	while wet < 11 and y > c.y - 60:
		if is_water(getg(c.x, y)): wet += 1
		for x in range(c.x - 1, c.x + 2): setg(x, y, G.PLANK if wet > 0 else G.COBBLE); obj[y * N + x] = 0; reserved[y * N + x] = 1
		y -= 1
	area(c.x - 5, y + 1, 11, 3, G.PLANK); clear(c.x - 5, y + 1, 11, 3)
	put(c.x - 4, y + 1, "barrel"); put(c.x + 4, y + 1, "crate"); put(c.x + 5, y + 3, "lamp"); put(c.x - 5, y + 3, "lamp"); put(c.x - 4, y + 6, "boat"); put(c.x + 4, y + 7, "boat")
	places.append({name = "Avelmere", x = c.x, y = c.y, town = true}); places.append({name = "Merewater", x = LAKE.x, y = LAKE.y, water = true})

func _clearing(x: int, y: int, r: int, g: int) -> void:
	var w := noise(60, 0.15, 2)
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var d := Vector2(i, j).length() + w.get_noise_2d(x + i, y + j) * 3.0
			if d < r and not (getg(x + i, y + j) in [G.ROAD, G.PLANK]): setg(x + i, y + j, g)
			if d < r and reserved[(y + j) * N + x + i] == 0: reserved[(y + j) * N + x + i] = 2
func _ring(x: int, y: int, r: float, n: int, names: Array) -> void:
	for k in n:
		var a := TAU * k / n + 0.2; put(x + roundi(cos(a) * r), y + roundi(sin(a) * r * 0.8), names[k % names.size()])
func place(name: String, x: int, y: int) -> void: places.append({name = name, x = x, y = y})

func _landmarks() -> void:
	_clearing(185, 395, 15, G.ELF); _ring(185, 388, 7, 9, ["standingstone"]); place("Silverglade", 185, 395)
	_ring(185, 395, 14, 20, ["flowers_elf", "glowcap", "elfbush", "flowers_white"]); sign_at(192, 399, "SILVERGLADE\nThe stones were singing before the first elf heard them.")
	_clearing(645, 300, 11, G.ROCK); put(640, 295, "mine"); put(645, 295, "crate"); put(646, 297, "barrel"); put(651, 299, "tent"); put(648, 303, "campfire"); put(636, 297, "lamp"); place("Deepdelve Mine", 645, 300)
	sign_at(643, 303, "DEEPDELVE MINE\nClosed until the picks are mended.")
	_clearing(325, 120, 13, G.SNOW); _ruin(315, 110, 17, 12); _ring(325, 128, 9, 5, ["icecrystal"]); place("Frosthold Ruins", 325, 120)
	_clearing(868, 556, 14, G.ASH); _ruin(858, 545, 20, 13); _ring(868, 562, 11, 7, ["obsidian", "vent"]); place("The Brass Ruins", 868, 556); sign_at(860, 561, "Do not wake the gears.")
	_clearing(240, 775, 11, G.MUD); put(236, 771, "tent"); put(241, 774, "campfire"); put(246, 770, "barrel"); _ring(240, 776, 9, 8, ["grave", "mushroom", "glowcap"]); place("Gloomfen Camp", 240, 775)
	_clearing(715, 788, 15, G.GRASS)
	for j in range(-5, 6):
		for i in range(-8, 9):
			var d := Vector2(i / 1.5, j).length()
			if d < 4.6: setg(715 + i, 783 + j, G.DEEP if d < 2.4 else G.SHALLOW); obj[(783 + j) * N + 715 + i] = 0
	_ring(715, 784, 11, 11, ["palm", "palm", "reeds"]); put(707, 796, "tent"); put(711, 798, "campfire"); place("Sunwell Oasis", 715, 790)
	_clearing(600, 125, 8, G.SNOW); put(596, 121, "tent"); put(600, 121, "campfire"); put(604, 120, "crate"); place("Northwatch Camp", 600, 125)
	# Southport: follow the last road east to the sea and build a pier
	var x := 905; var wet := 0
	while wet < 9 and x < N - 6:
		if is_water(getg(x, 830)): wet += 1
		for y in range(829, 832): setg(x, y, G.PLANK if wet > 0 else G.ROAD); reserved[y * N + x] = 1; obj[y * N + x] = 0
		x += 1
	area(x - 3, 826, 3, 9, G.PLANK); put(x - 2, 826, "lamp"); put(x - 2, 834, "lamp"); put(x - 6, 827, "boat"); put(903, 826, "crate"); put(905, 826, "barrel"); put(901, 834, "stall_blue"); place("Southport Pier", 905, 830)

func _ruin(x: int, y: int, w: int, h: int) -> void:
	for j in h:
		for i in w:
			if rng.randf() < 0.72 and not (getg(x + i, y + j) in [G.ROAD, G.PLANK]): setg(x + i, y + j, G.STONEFLOOR)
			reserved[(y + j) * N + x + i] = 1
	for i in w:
		for yy: int in [y, y + h - 1]:
			if rng.randf() < 0.55 and absi(i - w / 2) > 2: put(x + i, yy, "ruinwall")
	for j in range(2, h - 1, 3):
		for xx: int in [x + 3, x + w - 4]: put(xx, y + j, ["pillar", "pillar_broken", "pillar_broken"][rng.randi() % 3])

func _scatter() -> void:
	# For each biome: [chance per tile of a tree-sized thing, its table, chance of small plants, its table]
	var T := {
		B.PLAINS: [0.035, ["oak", "oak2", "birch", "oak2", "bush", "berrybush", "rock", "maple"], 0.17, ["tallgrass", "tallgrass", "tallgrass", "flowers_red", "flowers_blue", "flowers_white"]],
		B.FOREST: [0.2, ["oak", "oak", "oak2", "oak2", "birch", "maple", "pine", "bush", "berrybush", "stump", "boulder"], 0.2, ["fern", "fern", "tallgrass", "mushroom", "flowers_white"]],
		B.ELF: [0.17, ["silverwood", "silverwood", "silverwood", "birch", "willow", "elfbush", "elfbush"], 0.24, ["flowers_elf", "fern", "flowers_elf", "tallgrass", "glowcap", "flowers_white"]],
		B.MOUNTAIN: [0.06, ["pine", "pine", "boulder", "boulder", "rock", "deadtree"], 0.06, ["drygrass", "rock", "flowers_blue"]],
		B.FROZEN: [0.085, ["snowpine", "snowpine", "snowpine", "snowpine", "snowrock", "snowbush", "icecrystal"], 0.03, ["frostbloom", "frostbloom", "bones"]],
		B.DESERT: [0.035, ["cactus", "cactus", "cactus", "sandstone", "sandstone", "deadtree"], 0.05, ["drygrass", "scrub", "drygrass", "bones"]],
		B.SWAMP: [0.14, ["mangrove", "mangrove", "willow", "deadtree", "bush"], 0.2, ["reeds", "fern", "mushroom", "reeds", "glowcap"]],
		B.ASH: [0.07, ["charred", "charred", "ashrock", "ashrock", "obsidian"], 0.08, ["ashgrass", "ashgrass", "bones", "vent", "ashgrass"]],
		B.LAKE: [0.0, ["rock"], 0.12, ["reeds"]], B.OCEAN: [0.0, ["rock"], 0.0, ["rock"]]}
	var clump := noise(70, 0.045, 3); var meadow := noise(71, 0.06, 2)
	for y in N:
		for x in N:
			var i := y * N + x
			if reserved[i] == 1 or obj[i]: continue
			var g := ground[i]
			if g == G.SHALLOW:
				if biome[i] in [B.LAKE, B.SWAMP, B.PLAINS] and rng.randf() < 0.07: obj[i] = Defs.obj_id("lilypad" if rng.randf() < 0.6 else "reeds")
				continue
			if g == G.BOG:
				if rng.randf() < 0.1: obj[i] = Defs.obj_id(["lilypad", "reeds", "mangrove"][rng.randi() % 3])
				continue
			if g in [G.DEEP, G.CLIFF, G.LAVA, G.ICE, G.ROAD, G.COBBLE, G.PLANK]: continue
			if g == G.BEACH:
				if rng.randf() < 0.012: obj[i] = Defs.obj_id("palm" if y > 560 else "rock")
				elif rng.randf() < 0.03: obj[i] = Defs.obj_id("drygrass")
				continue
			var t: Array = T[biome[i]]; var c := clampf(0.9 + clump.get_noise_2d(x, y) * 2.4, 0.3, 2.2)
			if reserved[i] == 0 and rng.randf() < t[0] * c:
				# leave breathing room so you can always squeeze through a forest
				if obj[i - 1] == 0 or obj[i - N] == 0: obj[i] = Defs.obj_id(t[1][rng.randi() % t[1].size()])
			elif rng.randf() < t[2] * clampf(1.0 + meadow.get_noise_2d(x, y) * 2.5, 0.1, 2.5): obj[i] = Defs.obj_id(t[3][rng.randi() % t[3].size()])

func _map_image() -> void:
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGB8); var cols: Array[Color] = []
	for h: String in Defs.GROUND_COLOR: cols.append(Color(h))
	var treecol := {"silverwood": Color("2f8f8c"), "snowpine": Color("7fa3ad"), "maple": Color("a2602c"), "cactus": Color("6d8a48"), "charred": Color("2a2422")}
	for y in N:
		for x in N:
			var i := y * N + x; var c := cols[ground[i]]; var o: Dictionary = Defs.OBJ[obj[i]]
			if o.has("tree") or o.n == "cactus": c = c.lerp(treecol.get(o.n, Color("27481f")), 0.75)
			elif o.n == "fence" or o.n == "wheat": c = c.lerp(Color("c9a84e"), 0.6)
			if ground[i] == G.CLIFF and y + 1 < N and ground[i + N] != G.CLIFF: c = c.darkened(0.35)
			elif ground[i] == G.CLIFF and ground[i - N] != G.CLIFF: c = c.lightened(0.3)
			img.set_pixel(x, y, c)
	for b: Dictionary in buildings:
		img.fill_rect(Rect2i(b.x, b.y, b.w, b.h), Color({red = "a5503c", slate = "5d6c82", thatch = "b59b54", green = "47725c"}[b.roof]))
	img.save_png("res://data/map.png")
