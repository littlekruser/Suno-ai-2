class_name World
extends RefCounted
## The world's facts: what is on each tile, what blocks you, and how to walk from A to B.
## Knows nothing about pictures or the player, so it can be tested (and later shared in co-op) on its own.

const N := Defs.SIZE
const T := Defs.TILE
var ground: PackedByteArray
var obj: PackedByteArray
var biome: PackedByteArray
var info: Dictionary
var signs := {}                 ## tile -> text

func _init() -> void:
	var f := FileAccess.open_compressed("res://data/world.dat", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	ground = f.get_buffer(N * N); obj = f.get_buffer(N * N); biome = f.get_buffer(N * N); f.close()
	info = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	for s: Dictionary in info.signs: signs[Vector2i(s.x, s.y)] = s.text

static func tile_of(p: Vector2) -> Vector2i: return Vector2i((p / T).floor())
static func centre(t: Vector2i) -> Vector2: return (Vector2(t) + Vector2(0.5, 0.5)) * T
static func inside(t: Vector2i) -> bool: return t.x >= 0 and t.y >= 0 and t.x < N and t.y < N
func ground_at(t: Vector2i) -> int: return ground[t.y * N + t.x] if inside(t) else Defs.G.DEEP
func obj_at(t: Vector2i) -> int: return obj[t.y * N + t.x] if inside(t) else 0
func biome_at(t: Vector2i) -> int: return biome[t.y * N + t.x] if inside(t) else 0
func spawn() -> Vector2: return centre(Vector2i(info.spawn[0], info.spawn[1]))

## Repeatable "random" number 0..1 for a tile, so each tree always stands in the same spot.
static func hash01(t: Vector2i, salt: int) -> float:
	var h := (t.x * 374761393 + t.y * 668265263 + salt * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0

## Exact pixel where an object touches the ground.
func obj_pos(t: Vector2i, id: int) -> Vector2:
	var p := centre(t) + Vector2(0, 8)
	if not Defs.OBJ[id].has("fix"): p += Vector2(hash01(t, 1) - 0.5, hash01(t, 2) - 0.5) * 15.0
	return p

func town_at(t: Vector2i) -> String:
	var w: Dictionary = info.town
	return w.name if Rect2i(w.x, w.y, w.w, w.h).has_point(t) else ""
func region_name(t: Vector2i) -> String:
	var town := town_at(t)
	if town != "": return town
	for p: Dictionary in info.places:
		if not p.has("town") and not p.has("water") and Vector2(t).distance_to(Vector2(p.x, p.y)) < 16.0: return p.name
	return Defs.BIOME_NAME[biome_at(t)]

func speed_at(p: Vector2) -> float:
	match ground_at(tile_of(p)):
		Defs.G.BOG: return 0.55
		Defs.G.MUD, Defs.G.SNOW, Defs.G.DESERT: return 0.92
	return 1.0

## Pushes a round body of the given radius out of anything solid, so you slide along walls and trees.
func push_out(p: Vector2, radius: float) -> Vector2:
	for pass_n in 3:
		var t := tile_of(p); var moved := false
		for y in range(t.y - 2, t.y + 3):
			for x in range(t.x - 2, t.x + 3):
				var c := Vector2i(x, y)
				if absi(x - t.x) <= 1 and absi(y - t.y) <= 1 and ground_at(c) in Defs.GROUND_SOLID:
					var q := _push(p, Rect2(Vector2(c) * T, Vector2(T, T)), radius)
					if q != p: p = q; moved = true
				var id := obj_at(c)
				if id == 0: continue
				var d: Dictionary = Defs.OBJ[id]; var q2 := p
				if d.has("r"): q2 = _push(p, Rect2(obj_pos(c, id) - Vector2(0, 2), Vector2.ZERO), radius + d.r)
				elif d.has("hw"): q2 = _push(p, Rect2(obj_pos(c, id) - Vector2(d.hw, d.hh * 2), Vector2(d.hw, d.hh) * 2), radius)
				if q2 != p: p = q2; moved = true
		if not moved: break
	return p
static func _push(p: Vector2, r: Rect2, radius: float) -> Vector2:
	var near := p.clamp(r.position, r.end); var d := p - near; var L := d.length()
	if L >= radius: return p
	if L > 0.001: return near + d / L * radius
	# centre is inside the box: leave by the nearest side
	var gaps := [p.x - r.position.x, r.end.x - p.x, p.y - r.position.y, r.end.y - p.y]; var k := gaps.find(gaps.min())
	match k:
		0: return Vector2(r.position.x - radius, p.y)
		1: return Vector2(r.end.x + radius, p.y)
		2: return Vector2(p.x, r.position.y - radius)
	return Vector2(p.x, r.end.y + radius)
func is_free(p: Vector2, radius: float) -> bool: return push_out(p, radius).distance_to(p) < 0.5

func move(p: Vector2, step: Vector2, radius: float) -> Vector2:
	var q := push_out(p + step, radius)
	if is_free(q, radius): return q
	for part: Vector2 in [Vector2(step.x, 0), Vector2(0, step.y)]:
		q = push_out(p + part, radius)
		if is_free(q, radius): return q
	return p

func tile_blocked(t: Vector2i) -> bool: return ground_at(t) in Defs.GROUND_SOLID
## Walking route for tap-to-move. Looks within a square around the player; goes as near as it can.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := tile_of(from); var b := tile_of(to); const R := 34
	b = b.clamp(a - Vector2i(R, R), a + Vector2i(R, R))
	var g := AStarGrid2D.new(); g.region = Rect2i(a.x - R, a.y - R, R * 2 + 1, R * 2 + 1)
	g.cell_size = Vector2(T, T); g.offset = Vector2(T, T) / 2.0; g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; g.update()
	for y in range(a.y - R, a.y + R + 1):
		for x in range(a.x - R, a.x + R + 1):
			var t := Vector2i(x, y)
			if tile_blocked(t): g.set_point_solid(t)
			var id := obj_at(t)
			if id:
				var d: Dictionary = Defs.OBJ[id]
				if d.has("r"): g.set_point_solid(t)
				elif d.has("hw"):
					var p := obj_pos(t, id); var lo := tile_of(p - Vector2(d.hw + 5, d.hh * 2 + 5)); var hi := tile_of(p + Vector2(d.hw + 5, 5))
					for yy in range(lo.y, hi.y + 1):
						for xx in range(lo.x, hi.x + 1):
							var s := Vector2i(xx, yy)
							if g.is_in_boundsv(s) and Rect2(p - Vector2(d.hw, d.hh * 2), Vector2(d.hw, d.hh) * 2).grow(6).has_point(centre(s)) or s == t: g.set_point_solid(s)
	g.set_point_solid(a, false)
	return g.get_point_path(a, b, true)
