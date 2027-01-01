extends Node
## Ties everything together: starts the world, reads controls, saves, and moves time along.

const ZOOMS := [1.25, 1.5, 2.0, 2.5, 3.0, 4.0]
const AUTOSAVE := 60.0
const SETTINGS := "user://settings.json"
var world := World.new()
var view := WorldView.new()
var player := Player.new()
var clock := DayClock.new()
var cam := Camera2D.new()
var hud := Hud.new()
var playing := false
var touch := DisplayServer.is_touchscreen_available()
var settings := {text_size = 1.0, zoom = 2.0, fullscreen = false}
var played := 0.0                       # total seconds played
var _since_save := 0.0
var _region := ""
var _target := {}                       # thing in reach: {kind, tile}
var _touches := {}                      # finger -> {from, now, t, role}
var _pinch := 0.0
var _drift := 0.0

func _ready() -> void:
	if touch: settings.zoom = 1.5
	_load_settings(); _shape()
	add_child(view); view.setup(world); player.world = world; view.sorted.add_child(player); player.position = world.spawn()
	add_child(cam); cam.make_current(); add_child(hud); hud.setup(world, settings)
	get_viewport().size_changed.connect(_shape)
	hud.new_game.connect(start_new); hud.continue_game.connect(start_saved); hud.resume.connect(hud.close)
	hud.save_now.connect(func() -> void: hud.toast("Game saved" if save() else "Could not save!"))
	hud.to_title.connect(func() -> void: save(); playing = false; hud.show_title())
	hud.interact.connect(_use); hud.setting_changed.connect(_setting)
	hud.show_title(); _refresh(0.0)

## Turn the layout sideways or upright to match the screen.
func _shape() -> void:
	var w := get_window(); var big := Vector2i(900, 506) if touch else Vector2i(1280, 720)        # phones get a closer, larger interface
	var want := big if w.size.x >= w.size.y else Vector2i(big.y, big.x)
	if w.content_scale_size != want: w.content_scale_size = want

func start_new() -> void:
	if FileAccess.file_exists(SaveGame.file()): DirAccess.copy_absolute(SaveGame.file(), SaveGame.dir + "/before_new_game.json")
	clock.minutes = 8 * 60.0; played = 0.0; player.position = world.spawn(); player.facing = 0; _begin(); save()
func start_saved() -> void:
	var d := SaveGame.read()
	if d.is_empty(): hud.show_title(); return
	clock.minutes = d.minutes; played = d.get("played", 0.0); player.facing = clampi(int(d.get("facing", 0)), 0, 3)
	var p := Vector2(d.x, d.y); p = world.push_out(p, Player.RADIUS)
	player.position = p if world.is_free(p, Player.RADIUS) else world.spawn(); _begin()     # the map may have changed since that save
func _begin() -> void:
	playing = true; player.path.clear(); _region = ""; _since_save = 0.0; hud.play.visible = true; hud.close(); cam.position = player.position; _refresh(0.0)
func save() -> bool:
	_since_save = 0.0
	return SaveGame.write({x = player.position.x, y = player.position.y, facing = player.facing, minutes = clock.minutes, played = played})

func _process(dt: float) -> void:
	if playing and hud.open_name == "":
		player.wish = _wish(); player.step(dt); clock.advance(dt); played += dt; _since_save += dt
		if _since_save > AUTOSAVE: save()
		_look_for_things()
		var r := world.region_name(World.tile_of(player.position))
		if r != _region:
			if _region != "" and world.town_at(World.tile_of(player.position)) != "": save()
			_region = r; hud.banner(r)
	_refresh(dt)

func _refresh(dt: float) -> void:
	var z := float(settings.zoom); cam.zoom = Vector2(z, z); var aim := player.position + Vector2(0, -12)
	if not playing: _drift += dt; aim = world.spawn() + Vector2(sin(_drift * 0.09) * 420.0, -60 + cos(_drift * 0.07) * 160.0)
	cam.position = aim if dt == 0.0 or not playing else cam.position.lerp(aim, 1.0 - exp(-dt * 9.0))
	view.sky = clock.sky(); player.visible = playing
	view.update_view(cam.position, get_viewport().get_visible_rect().size / z, player.position if playing else Vector2(-9999, -9999), dt)
	if playing:
		hud.tick(player.position, player.facing, clock, ({sign = "Read Sign", bed = "Sleep Until Morning"}.get(_target.get("kind", ""), "") as String))

# ---- controls --------------------------------------------------------------
func _wish() -> Vector2:
	var k := func(a: Key, b: Key) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	var v := Vector2(k.call(KEY_D, KEY_RIGHT) - k.call(KEY_A, KEY_LEFT), k.call(KEY_S, KEY_DOWN) - k.call(KEY_W, KEY_UP))
	if v == Vector2.ZERO and hud.stick_on:
		v = (hud.stick_to - hud.stick_from) / 74.0
		if v.length() < 0.18: v = Vector2.ZERO
	return v.limit_length(1.0)

func _look_for_things() -> void:
	_target = {}; var best := 46.0; var t := World.tile_of(player.position)
	for y in range(t.y - 2, t.y + 3):
		for x in range(t.x - 2, t.x + 3):
			var id := world.obj_at(Vector2i(x, y)); var n: String = Defs.OBJ[id].n
			if n in ["sign", "bed"]:
				var d := world.obj_pos(Vector2i(x, y), id).distance_to(player.position)
				if d < best: best = d; _target = {kind = n, tile = Vector2i(x, y)}
func _use() -> void:
	match _target.get("kind", ""):
		"sign":
			var text: String = world.signs.get(_target.tile, "The paint has worn away."); var cut := text.find("\n"); hud.show_message("Signpost" if cut < 0 or cut > 24 else text.left(cut), text if cut < 0 or cut > 24 else text.substr(cut + 1))
		"bed": clock.sleep_till_morning(); save(); hud.toast("You wake rested. Game saved.")

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_F11: _setting("fullscreen")
			KEY_ESCAPE: _back()
			KEY_M: _toggle_map()
			KEY_F5: if playing: hud.toast("Game saved" if save() else "Could not save!")
			KEY_E, KEY_SPACE: if hud.open_name == "": _use()
			KEY_EQUAL, KEY_KP_ADD: _zoom(1)
			KEY_MINUS, KEY_KP_SUBTRACT: _zoom(-1)
	if not playing or hud.open_name != "": _touches.clear(); hud.stick_on = false; return
	if e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(-1)
		elif e.button_index == MOUSE_BUTTON_LEFT: _tap(e.position)
	elif e is InputEventScreenTouch: _finger(e)
	elif e is InputEventScreenDrag and _touches.has(e.index):
		_touches[e.index].now = e.position
		if _touches.size() == 2:
			var v := _touches.values(); var d: float = v[0].now.distance_to(v[1].now)
			if _pinch == 0.0: _pinch = d
			elif d > _pinch * 1.2: _zoom(1); _pinch = d
			elif d < _pinch / 1.2: _zoom(-1); _pinch = d
		elif _touches[e.index].stick and (hud.stick_on or e.position.distance_to(_touches[e.index].from) > 14.0):
			hud.stick_on = true; hud.stick_from = _touches[e.index].from; hud.stick_to = e.position
func _toggle_map() -> void:
	if not playing: return
	if hud.open_name == "map": hud.close()
	else: hud.show_map()
func _finger(e: InputEventScreenTouch) -> void:
	if e.pressed:
		_touches[e.index] = {from = e.position, now = e.position, t = Time.get_ticks_msec(), stick = e.position.x < get_viewport().get_visible_rect().size.x * 0.5}
		if _touches.size() == 2:                                   # two fingers = zoom, so neither counts as walking
			_pinch = 0.0; hud.stick_on = false
			for k: int in _touches: _touches[k].stick = false; _touches[k].t = -99999
	elif _touches.has(e.index):
		var f: Dictionary = _touches[e.index]; _touches.erase(e.index)
		if f.stick and hud.stick_on: hud.stick_on = false
		elif Time.get_ticks_msec() - f.t < 350 and not e.canceled: _tap(e.position)
func _tap(p: Vector2) -> void: player.walk_to(get_viewport().get_canvas_transform().affine_inverse() * p)
func _zoom(by: int) -> void:
	var i := ZOOMS.find(float(settings.zoom)); settings.zoom = ZOOMS[clampi((2 if i < 0 else i) + by, 0, ZOOMS.size() - 1)]; _store_settings()
func _back() -> void:
	match hud.open_name:
		"": hud.show_pause()
		"title": pass
		"confirm": hud.show_title()
		_:
			if playing: hud.close()
			else: hud.show_title()

# ---- settings and leaving -----------------------------------------------------
func _setting(k: String) -> void:
	if k == "text_size": settings.text_size = {1.0: 1.25, 1.25: 1.5}.get(float(settings.text_size), 1.0)
	else: settings.fullscreen = not (DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]); DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_store_settings(); hud.restyle()
func _store_settings() -> void:
	var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(settings))
func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS): return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
	if d is Dictionary:
		if float(d.get("text_size", 1)) in [1.0, 1.25, 1.5]: settings.text_size = float(d.text_size)
		if float(d.get("zoom", 2)) in ZOOMS: settings.zoom = float(d.zoom)
		settings.fullscreen = bool(d.get("fullscreen", false))
	if settings.fullscreen and DisplayServer.get_name() != "headless" and not OS.has_feature("web"): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and playing: save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST: _back()
