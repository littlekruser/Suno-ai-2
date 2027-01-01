class_name Player
extends Node2D
## The hero. Something else decides where they want to go (`wish`), so keyboard, joystick, tap - or one day a co-op friend - all work the same.

const SPEED := 160.0        # pixels per second = 5 tiles per second
const RADIUS := 7.0
var world: World
var wish := Vector2.ZERO    # direction asked for this frame, length 0..1
var path := PackedVector2Array()
var facing := 0             # 0 down, 1 left, 2 right, 3 up
var _anim := 0.0
var _stuck := 0.0
var _sprite := Sprite2D.new()

func _ready() -> void:
	_sprite.texture = preload("res://art/player.png"); _sprite.hframes = 5; _sprite.vframes = 4; _sprite.offset = Vector2(0, -19); add_child(_sprite)

func walk_to(p: Vector2) -> void:
	path = world.find_path(position, p); _stuck = 0.0
	if path.size() > 1: path.remove_at(0)

func step(dt: float) -> void:
	var dir := wish.limit_length(1.0)
	if dir != Vector2.ZERO: path.clear()
	elif path.size() > 0:
		while path.size() > 0 and position.distance_to(path[0]) < 5.0: path.remove_at(0)
		if path.size() > 0: dir = position.direction_to(path[0])
	var before := position; var left := minf(dt, 0.25)
	while left > 0.0 and dir != Vector2.ZERO:                 # small steps, so a slow phone can never skip through a wall
		var s := minf(left, 1.0 / 60.0); left -= s; position = world.move(position, dir * SPEED * world.speed_at(position) * s, RADIUS)
	if path.size() > 0:
		_stuck = _stuck + dt if position.distance_to(before) < SPEED * dt * 0.2 else 0.0
		if _stuck > 0.5: path.clear()
	if dir != Vector2.ZERO:
		if absf(dir.x) > absf(dir.y) * 0.9: facing = 2 if dir.x > 0 else 1
		else: facing = 0 if dir.y > 0 else 3
		_anim += dt * 8.0 * maxf(0.5, dir.length()); _sprite.frame_coords = Vector2i(1 + int(_anim) % 4, facing)
	else: _anim = 0.0; _sprite.frame_coords = Vector2i(0, facing)
