class_name WorldView
extends Node2D
## Draws the world around the camera: land, plants, buildings, night lighting. Only what is near you exists.

const T := Defs.TILE
const CH := 16                       # a chunk is 16x16 tiles
var world: World
var sheet: Texture2D = preload("res://art/objects.png")
var roofs := {red = preload("res://art/roof_red.png"), slate = preload("res://art/roof_slate.png"), thatch = preload("res://art/roof_thatch.png"), green = preload("res://art/roof_green.png")}
var regions: Dictionary
var sorted := Node2D.new()           # everything that overlaps by depth, the player included
var buildings: Array[Building] = []
var chunks := {}                     # chunk -> {node, lights, trees}
var _queue: Array[Vector2i] = []
var _ground := Node2D.new()
var _night := Node2D.new()
var _smoke := Node2D.new()
var _view := Rect2()
var _sway := ShaderMaterial.new()
var sky := Color.WHITE

func setup(w: World) -> void:
	world = w; regions = JSON.parse_string(FileAccess.get_file_as_string("res://art/objects.json"))
	_sway.shader = preload("res://src/sway.gdshader")
	var m := ShaderMaterial.new(); m.shader = preload("res://src/ground.gdshader")
	m.set_shader_parameter("tiles", ImageTexture.create_from_image(Image.create_from_data(World.N, World.N, false, Image.FORMAT_R8, w.ground)))
	m.set_shader_parameter("atlas", preload("res://art/ground.png")); m.set_shader_parameter("noise", preload("res://art/noise.png"))
	_ground.material = m; _ground.draw.connect(func() -> void: _ground.draw_rect(_view, Color.WHITE)); add_child(_ground)
	sorted.y_sort_enabled = true; add_child(sorted)
	for d: Dictionary in w.info.buildings:
		for k: String in ["x", "y", "w", "h", "door"]: d[k] = int(d[k])
		var b := Building.new(); b.setup(d, self); b.add_walls(sorted); sorted.add_child(b); buildings.append(b)
	_smoke.draw.connect(_draw_smoke); _smoke.z_index = 5; add_child(_smoke)
	var n := ShaderMaterial.new(); n.shader = preload("res://src/light.gdshader"); _night.material = n; _night.z_index = 50
	_night.draw.connect(func() -> void: _night.draw_rect(_view, Color.WHITE)); add_child(_night)

func region(n: String) -> Rect2:
	var r: Array = regions[n]; return Rect2(r[0], r[1], r[2], r[3])
func sprite(n: String) -> Sprite2D:
	var s := Sprite2D.new(); s.texture = sheet; s.region_enabled = true; s.region_rect = region(n); return s

func update_view(centre: Vector2, size: Vector2, player: Vector2, dt: float, all_now := false) -> void:
	_view = Rect2(centre - size / 2.0, size).grow(48); _ground.queue_redraw()
	var lo := Vector2i((_view.position / (T * CH)).floor()); var hi := Vector2i(((_view.end + Vector2(0, 100)) / (T * CH)).floor())
	for c: Vector2i in chunks.keys():
		if c.x < lo.x - 1 or c.y < lo.y - 1 or c.x > hi.x + 1 or c.y > hi.y + 1: chunks[c].node.queue_free(); chunks.erase(c)
	_queue.clear()
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			if not chunks.has(Vector2i(x, y)): _make_chunk(Vector2i(x, y))       # on screen: must exist now
	if not all_now:                                                           # just off screen: prepare one per frame
		for y in range(lo.y - 1, hi.y + 2):
			for x in range(lo.x - 1, hi.x + 2):
				if not chunks.has(Vector2i(x, y)): _make_chunk(Vector2i(x, y)); y = 1 << 20; break
			if y > 1 << 19: break
	for b in buildings: b.update_cover(player, dt)
	_fade_trees(player, dt); _light(player); _smoke.queue_redraw()

func _make_chunk(c: Vector2i) -> void:
	var node := Node2D.new(); node.y_sort_enabled = true; var lights := []; var trees := []
	for y in range(c.y * CH, (c.y + 1) * CH):
		for x in range(c.x * CH, (c.x + 1) * CH):
			var t := Vector2i(x, y); var id := world.obj_at(t)
			if id == 0: continue
			var d: Dictionary = Defs.OBJ[id]; var s := sprite(d.n); var p := world.obj_pos(t, id)
			s.position = p; s.offset = Vector2(0, -s.region_rect.size.y / 2.0 + d.get("foot", 6)); s.flip_h = not d.has("fix") and World.hash01(t, 3) > 0.5
			if d.has("sway"): s.material = _sway
			if not d.has("fix"): var v := 0.9 + 0.16 * World.hash01(t, 4); s.modulate = Color(v, v, v * 0.98)
			node.add_child(s)
			if d.has("tree"): trees.append(s)
			if d.has("light"): lights.append([p - Vector2(0, s.region_rect.size.y * (0.75 if d.n == "lamp" else 0.35)), Color(d.light[0]), float(d.light[1]), d.n in ["campfire", "forge", "hearth"], d.n in ["forge", "hearth"]])
	sorted.add_child(node); chunks[c] = {node = node, lights = lights, trees = trees}

func _fade_trees(player: Vector2, dt: float) -> void:
	for c: Vector2i in chunks:
		for s: Sprite2D in chunks[c].trees:
			var d := s.position - player; var z := s.region_rect.size
			var hide := d.y > 2 and d.y < z.y - 12 and absf(d.x) < z.x * 0.42
			if hide or s.modulate.a < 1.0: s.modulate.a = move_toward(s.modulate.a, 0.42 if hide else 1.0, dt * 4.0)

func _light(player: Vector2) -> void:
	var dark := 1.0 - sky.get_luminance(); var in_house := false
	for b in buildings:
		if b.rect.has_point(World.tile_of(player)): in_house = true
	_night.visible = dark > 0.02
	if not _night.visible: return
	_night.queue_redraw()
	var all: Array = [[player - Vector2(0, 14), Color(0.62, 0.56, 0.46), 105.0, false]]
	for c: Vector2i in chunks:
		for l: Array in chunks[c].lights:
			if (not l[4] or in_house) and _view.grow(l[2]).has_point(l[0]): all.append(l)
	for b in buildings:
		if not b.rect.has_point(World.tile_of(player)):
			for l: Array in b.lights:
				if _view.grow(l[2]).has_point(l[0]): all.append([l[0], l[1], l[2], false])
		else: all.append([Vector2(b.rect.get_center()) * T, Color("ffc880"), 190.0, false])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_squared_to(player) < b[0].distance_squared_to(player))
	var ls := PackedVector4Array(); var cs := PackedVector4Array(); var n := mini(all.size(), 32)
	for i in n:
		var l: Array = all[i]; var k := minf(1.0, dark * 1.5); ls.append(Vector4(l[0].x, l[0].y, l[2], 1.0 if l[3] else 0.0)); cs.append(Vector4(l[1].r, l[1].g, l[1].b, 0) * k)
	ls.resize(32); cs.resize(32); var m := _night.material as ShaderMaterial
	m.set_shader_parameter("sky", Vector3(sky.r, sky.g, sky.b)); m.set_shader_parameter("count", n); m.set_shader_parameter("lights", ls); m.set_shader_parameter("colors", cs)

func _draw_smoke() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for b in buildings:
		if b.d.name == "Stables" or not b._cover.visible: continue
		var H: float = b.d.h * T; var o := b.position + Vector2(b.d.w * T * 0.72 + 10, (-H - 38) + (H - 18) * 0.36 - 26)
		if not _view.grow(60).has_point(o): continue
		for i in 7:
			var k := fposmod(t * 0.16 + i / 7.0 + b.d.x * 0.13, 1.0)
			_smoke.draw_circle(o + Vector2(sin(k * 5.0 + i) * 4.0 + k * 22.0, -k * 52.0), 2.0 + k * 7.0, Color(0.85, 0.86, 0.9, 0.34 * (1.0 - k)))
