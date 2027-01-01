extends SceneTree
## Plays the game without a screen and checks the rules hold. Run: godot --headless --path . -s tests/run_tests.gd
var fails := 0
var count := 0
var m: Node
func ok(c: bool, what: String) -> void:
	count += 1
	if not c: fails += 1
	print(("  ok    " if c else "  FAIL  ") + what)
func _init() -> void: _go.call_deferred()
func frames(n: int) -> void:
	for i in n: await process_frame
func _go() -> void:
	SaveGame.dir = "user://test_saves"                                   # never touches real saves
	for f: String in ["slot1.json", "slot1.backup.json", "slot1.new.json", "before_new_game.json"]: DirAccess.remove_absolute(SaveGame.dir + "/" + f)
	m = load("res://main.tscn").instantiate(); root.add_child(m); await frames(3)
	_world(); _walking(); _clock(); _saves(); await _play()
	print("\n%d checks, %d failed" % [count, fails]); quit(1 if fails else 0)

func _world() -> void:
	print("World"); var w: World = m.world; var N := World.N
	ok(w.ground.size() == N * N and w.obj.size() == N * N and w.biome.size() == N * N, "map data is complete")
	var seen := {}; for b in w.biome: seen[b] = seen.get(b, 0) + 1
	ok(range(10).all(func(b: int) -> bool: return seen.get(b, 0) > 2000), "all ten biomes exist and are a real size")
	var bad := 0; for i in N * N: if w.obj[i] >= Defs.OBJ.size() or w.ground[i] >= Defs.G.size(): bad += 1
	ok(bad == 0, "no unknown tiles or objects"); var art := JSON.parse_string(FileAccess.get_file_as_string("res://art/objects.json")) as Dictionary
	ok(Defs.OBJ.all(func(o: Dictionary) -> bool: return o.n == "" or art.has(o.n)), "every object has a picture")
	# spread out from the spawn point over walkable tiles
	var solid := PackedByteArray(); solid.resize(256); var osolid := PackedByteArray(); osolid.resize(256)
	for g: int in Defs.GROUND_SOLID: solid[g] = 1
	for i in Defs.OBJ.size(): osolid[i] = 1 if Defs.OBJ[i].has("r") or Defs.OBJ[i].has("hw") else 0
	var been := PackedByteArray(); been.resize(N * N); var s := World.tile_of(w.spawn()); var q := PackedInt32Array([s.y * N + s.x]); been[q[0]] = 1; var h := 0
	while h < q.size():
		var i := q[h]; h += 1
		for o: int in [1, -1, N, -N]:
			var j := i + o
			if j > 0 and j < N * N and not been[j] and not solid[w.ground[j]] and not osolid[w.obj[j]]: been[j] = 1; q.append(j)
	var near := func(x: int, y: int) -> bool:
		for dy in range(-2, 3): for dx in range(-2, 3): if been[(y + dy) * N + x + dx]: return true
		return false
	for p: Dictionary in w.info.places: if not p.has("water"): ok(near.call(int(p.x), int(p.y)), "can walk from Avelmere to " + p.name)
	for b: Dictionary in w.info.buildings:
		var inside := false; for y in range(b.y + 1, b.y + b.h - 1): for x in range(b.x + 1, b.x + b.w - 1): inside = inside or been[y * N + x] == 1
		ok(inside and been[(b.y + b.h - 1) * N + b.x + b.door] == 1, "can walk into " + b.name)
	var land := 0; var all := 0; var reach := {}
	for i in N * N:
		if not solid[w.ground[i]] and not osolid[w.obj[i]]: all += 1; land += been[i]
		if been[i]: reach[w.biome[i]] = reach.get(w.biome[i], 0) + 1
	ok(land > all * 0.9, "%d%% of open land can be reached on foot" % (100 * land / all))
	for b in range(1, 9): ok(reach.get(b, 0) > 2000, "can explore: " + Defs.BIOME_NAME[b])
	var first := N; var last := 0
	for x in N: if w.biome[512 * N + x] != Defs.B.OCEAN: first = mini(first, x); last = maxi(last, x)
	var secs := (last - first) * Defs.TILE / Player.SPEED; ok(secs >= 150, "walking straight coast to coast takes %.1f minutes" % (secs / 60.0))

func _walking() -> void:
	print("Walking"); var w: World = m.world; var r := RandomNumberGenerator.new(); r.seed = 1; var bad := 0
	for start: Vector2i in [Vector2i(480, 510), Vector2i(600, 460), Vector2i(645, 301), Vector2i(868, 560), Vector2i(493, 502)]:
		var p := w.push_out(World.centre(start), Player.RADIUS)
		for k in 120:
			var d := Vector2.from_angle(r.randf() * TAU)
			for i in 20:
				p = w.move(p, d * Player.SPEED / 60.0, Player.RADIUS)
				if w.tile_blocked(World.tile_of(p)) or not w.is_free(p, Player.RADIUS): bad += 1
	ok(bad == 0, "12,000 random steps never end inside a wall, tree or water")
	var e := Vector2(5, 5); for i in 300: e = w.move(e, Vector2(-3, -3), Player.RADIUS)
	ok(is_finite(e.x), "the edge of the world is safe")

func _clock() -> void:
	print("Day and night"); var c := DayClock.new(); c.minutes = 12 * 60; ok(c.sky() == Color.WHITE, "noon is fully bright"); c.minutes = 24 * 60; ok(c.sky().get_luminance() < 0.35 and c.day() == 2, "midnight is dark and starts a new day")
	c.minutes = 23 * 60; c.sleep_till_morning(); ok(c.day() == 2 and is_equal_approx(c.hour(), 7.0), "sleeping at night wakes you next morning"); c.minutes = 1440 + 120; c.sleep_till_morning(); ok(c.day() == 2 and is_equal_approx(c.hour(), 7.0), "sleeping after midnight wakes you the same morning")
	c.minutes = 1439; var a := c.sky(); c.minutes = 1441; ok(absf(a.r - c.sky().r) < 0.02, "no flicker at midnight")

func _saves() -> void:
	print("Saving"); ok(not SaveGame.exists(), "starts with no save"); ok(SaveGame.write({x = 100.5, y = 200.25, minutes = 777.0}), "save is written"); var d := SaveGame.read(); ok(d.x == 100.5 and d.y == 200.25 and d.minutes == 777.0, "save is read back exactly")
	SaveGame.write({x = 1.0, y = 2.0, minutes = 3.0}); var f := FileAccess.open(SaveGame.file(), FileAccess.WRITE); f.store_string("{ broken"); f.close(); ok(SaveGame.read().get("x") == 100.5, "a damaged save falls back to the backup")
	SaveGame.write({x = 9.0, y = 9.0, minutes = 9.0}); ok(SaveGame.read().x == 9.0 and SaveGame._parse(SaveGame.backup()).x == 100.5, "a damaged save never overwrites the backup")
	for x: String in ["slot1.json", "slot1.backup.json"]: DirAccess.remove_absolute(SaveGame.dir + "/" + x)

func button(text: String) -> Button:
	for b: Node in m.hud.root.find_children("*", "Button", true, false): if (b as Button).text.begins_with(text) and not b.is_queued_for_deletion(): return b
	return null
func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func touch(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.position = p; e.pressed = down; e.index = 0; m._unhandled_input(e)
func _play() -> void:
	print("Playing"); ok(m.hud.open_name == "title" and button("Continue") == null, "title shows, with no Continue before a first game")
	button("New Game").pressed.emit(); await frames(2); ok(m.playing and SaveGame.exists(), "New Game starts and saves")
	var p0: Vector2 = m.player.position; key(KEY_D, true); await frames(30); key(KEY_D, false); ok(m.player.position.x > p0.x + 20 and m.player.facing == 2, "D walks right"); await frames(2)
	p0 = m.player.position; key(KEY_UP, true); await frames(20); key(KEY_UP, false); await frames(2); ok(m.player.position.y < p0.y - 10, "Up arrow walks up")
	var r := Rect2(10, 20, 200, 200); ok(Hud.map_point(Vector2.ZERO, r) == r.position and Hud.map_point(Vector2.ONE * Defs.SIZE * Defs.TILE, r) == r.end and Hud.map_point(Vector2.ONE * Defs.SIZE * Defs.TILE / 2, r) == r.get_center(), "map dot mirrors your exact spot")
	# tap to walk into the inn from the plaza
	m.player.position = m.world.spawn(); m.player.walk_to(World.centre(Vector2i(493, 502))); for i in 900: m.player.step(1 / 60.0)
	ok(World.tile_of(m.player.position) == Vector2i(493, 502), "tap-to-move finds the inn door and goes in"); await frames(60)
	var inn: Building; for b: Building in m.view.buildings: if b.d.name.contains("Inn"): inn = b
	ok(not inn._cover.visible, "the roof lifts away while you are inside"); ok(m.hud.prompt.visible == false, "no prompt when nothing is in reach")
	m.player.position = World.centre(Vector2i(490, 502)); await frames(3); ok(m.hud.prompt.text == "Sleep Until Morning", "standing by a bed offers sleep"); m.clock.minutes = 22 * 60; button("Sleep").pressed.emit(); ok(m.clock.day() == 2, "sleeping works")
	m.player.position = World.centre(Vector2i(482, 511)); await frames(3); key(KEY_E, true); await frames(2); key(KEY_E, false); ok(m.hud.open_name == "message", "E reads the sign"); var t: float = m.clock.minutes; await frames(10); ok(m.clock.minutes == t, "time stops while a window is open"); m._back()
	key(KEY_M, true); await frames(2); key(KEY_M, false); ok(m.hud.open_name == "map", "M opens the map"); key(KEY_M, true); await frames(2); key(KEY_M, false); ok(m.hud.open_name == "", "M closes it again"); key(KEY_ESCAPE, true); await frames(2); key(KEY_ESCAPE, false); ok(m.hud.open_name == "pause", "Esc opens the menu"); m._back(); ok(m.hud.open_name == "", "and closes it")
	# joystick
	m.player.position = m.world.spawn(); p0 = m.player.position; touch(Vector2(200, 500), true); var d := InputEventScreenDrag.new(); d.position = Vector2(200, 560); m._unhandled_input(d); await frames(20); ok(m.player.position.y > p0.y + 10, "touch joystick walks"); touch(Vector2(200, 560), false); p0 = m.player.position; await frames(5); ok(m.player.position == p0, "letting go stops")
	# leave, come back
	m.player.position = World.centre(Vector2i(500, 506)); m.clock.minutes = 2000.0; m.hud.show_pause(); button("Save and Exit").pressed.emit(); await frames(2); ok(m.hud.open_name == "title" and not m.playing, "exit to title"); m.player.position = Vector2.ZERO; m.clock.minutes = 0
	button("Continue").pressed.emit(); ok(m.player.position.distance_to(World.centre(Vector2i(500, 506))) < 1 and absf(m.clock.minutes - 2000.0) < 0.5, "Continue puts you back at the same place and time")
	m._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST); m.hud.show_title(); m.playing = false; button("New Game").pressed.emit(); ok(m.hud.open_name == "confirm" and absf(SaveGame.read().minutes - 2000.0) < 0.5, "New Game asks before replacing a journey"); button("Keep").pressed.emit(); ok(m.hud.open_name == "title", "and you can back out")
	m.hud.show_confirm(); button("Yes").pressed.emit(); ok(SaveGame.read().minutes < 500 and FileAccess.file_exists(SaveGame.dir + "/before_new_game.json"), "confirming starts fresh, and the old journey is kept aside")
	# every screen, at every text size, on desktop and phone shapes, must fit
	var shapes := [Vector2i(1280, 720), Vector2i(900, 506), Vector2i(506, 900)]; var spill := []
	for z: Vector2i in shapes:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = z
		for s: float in [1.0, 1.25, 1.5]:
			m.settings.text_size = s; m.hud.restyle()
			for scr: Callable in [m.hud.show_title, m.hud.show_confirm, m.hud.show_pause, m.hud.show_settings.bind(m.hud.show_pause), m.hud.show_help, m.hud.show_map, m.hud.show_message.bind("SIGN", "North. ".repeat(40))]:
				scr.call(); await frames(3)
				for c: Node in m.hud._cover.find_children("*", "PanelContainer", true, false) + m.hud._cover.find_children("*", "Button", false, false):
					if not Rect2(Vector2.ZERO, m.hud.root.get_viewport_rect().size).grow(1).encloses((c as Control).get_global_rect()): spill.append([z, s, m.hud.open_name])
			m.hud.close(); m.hud.play.visible = true; await frames(3); var row := (m.hud.play.get_node("Row") as Control).get_global_rect()
			if row.end.x > m.hud.root.get_viewport_rect().size.x - 10: spill.append([z, s, "buttons", row])
	ok(spill.is_empty(), "every screen fits at every text size on desktop and phone %s" % str(spill.slice(0, 4)))
