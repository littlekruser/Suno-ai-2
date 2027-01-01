class_name Building
extends Node2D
## One walk-in house. Front wall + roof live here; the roof and wall lift away while you are inside.

var d: Dictionary
var rect: Rect2i
var art: WorldView
var _cover := Node2D.new()       # roof and tall front wall
var _stub := Node2D.new()        # low front wall seen from inside
var lights: Array = []           # window glow: [position, colour, radius]
const T := Defs.TILE

func setup(data: Dictionary, view: WorldView) -> void:
	d = data; art = view; rect = Rect2i(d.x, d.y, d.w, d.h)
	position = Vector2(d.x * T, (d.y + d.h) * T)
	add_child(_stub); add_child(_cover); _cover.draw.connect(_draw_cover); _stub.draw.connect(_draw_stub)
	_cover.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for i in d.w:
		if _is_window(i): lights.append([position + Vector2(i * T + 16, -14), Color("ffc060"), 75.0])
	lights.append([position + Vector2(d.door * T + 16, 2), Color("ffb050"), 60.0])
func _is_window(i: int) -> bool: return i > 0 and i < d.w - 1 and absi(i - int(d.door)) >= 2 and (i + int(d.door)) % 2 == 0

## Back and side walls are separate pieces so furniture and people overlap them correctly.
func add_walls(parent: Node2D) -> void:
	for i in d.w: _piece(parent, "wall_" + d.wall, Vector2(d.x + i, d.y))
	for j in range(1, d.h - 1):
		for x: int in [d.x, d.x + d.w - 1]:
			var s := _piece(parent, "wall_" + d.wall, Vector2(x, d.y + j)); s.region_rect.size.x = 12
			if x != d.x: s.position.x += 20
			s.modulate = Color(0.62, 0.6, 0.6)
func _piece(parent: Node2D, n: String, t: Vector2) -> Sprite2D:
	var s := art.sprite(n); s.centered = false; s.offset = Vector2(0, -64); s.position = Vector2(t.x * T, (t.y + 1) * T); parent.add_child(s); return s

func update_cover(player: Vector2, dt: float) -> void:
	var inside := Rect2(Vector2(rect.position) * T, Vector2(rect.size) * T).has_point(player)
	var behind := Rect2(d.x * T - 8, d.y * T - 46, d.w * T + 16, 50).has_point(player)
	var a := 0.0 if inside else (0.5 if behind else 1.0)
	_cover.modulate.a = move_toward(_cover.modulate.a, a, dt * 5.0); _cover.visible = _cover.modulate.a > 0.01
	_stub.visible = _cover.modulate.a < 0.95 and not behind
func is_open() -> bool: return _cover.modulate.a < 0.5 and not _stub.visible == false

func _pic(c: Node2D, n: String, p: Vector2, tint := Color.WHITE) -> void:
	var r := art.region(n); c.draw_texture_rect_region(art.sheet, Rect2(p, r.size), r, tint)
func _draw_stub() -> void:
	for i in d.w:
		if i != int(d.door): _pic(_stub, "stub_" + d.wall, Vector2(i * T, -64))
func _draw_cover() -> void:
	for i in d.w: _pic(_cover, ("door_" if i == int(d.door) else "window_" if _is_window(i) else "wall_") + d.wall, Vector2(i * T, -64))
	var W: float = d.w * T; var H: float = d.h * T; var tex := art.roofs[d.roof] as Texture2D
	_cover.draw_rect(Rect2(0, -62, W, 7), Color(0, 0, 0, 0.35))          # shade under the eaves
	var x0 := -9.0; var x1 := W + 9; var top := -H - 38; var bot := -56.0; var mid := top + (bot - top) * 0.36; var ins := minf((bot - top) * 0.36, W * 0.3)
	var A := Vector2(x0, top); var Bb := Vector2(x1, top); var C := Vector2(x1, bot); var D := Vector2(x0, bot); var L := Vector2(x0 + ins, mid); var R := Vector2(x1 - ins, mid)
	for f: Array in [[[A, Bb, R, L], 0.78], [[A, L, D], 0.92], [[Bb, C, R], 0.6], [[L, R, C, D], 1.05]]:
		var pts := PackedVector2Array(f[0]); var uv := PackedVector2Array(); for q in pts: uv.append(q / 32.0)
		_cover.draw_polygon(pts, PackedColorArray([Color(f[1], f[1], f[1])]), uv, tex)
	var dark := Color(0.12, 0.08, 0.07); var lite := Color(1, 0.95, 0.85, 0.35)
	_cover.draw_polyline(PackedVector2Array([A, Bb, C, D, A]), dark, 2.0)
	for e: Array in [[A, L], [D, L], [Bb, R], [C, R], [L, R]]: _cover.draw_line(e[0], e[1], lite, 2.0); _cover.draw_line(e[0] + Vector2(0, 2), e[1] + Vector2(0, 2), Color(0, 0, 0, 0.3), 1.0)
	_cover.draw_rect(Rect2(x0, bot - 3, x1 - x0, 4), dark.lightened(0.14))
	_pic(_cover, "chimney", Vector2(W * 0.72, mid - 24))
	if d.icon != "": _pic(_cover, d.icon, Vector2(d.door * T + 34, -50))
