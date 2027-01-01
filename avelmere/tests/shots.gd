extends SceneTree
## Takes pictures of the real game. xvfb-run godot --path . -s tests/shots.gd -- <out folder> [names...]
func _init() -> void: _go.call_deferred()
func _go() -> void:
	SaveGame.dir = "user://test_saves"
	var a := OS.get_cmdline_user_args(); var out := a[0]; var only := a.slice(1)
	var m: Node = load("res://main.tscn").instantiate(); root.add_child(m)
	await wait(6)
	if only.is_empty() or "title" in only: await snap(out, "title")
	m.start_new()
	m.hud._banner.visible = false
	var S := {plaza = [480, 510, 12, 2.0], town_wide = [480, 507, 12, 1.25], inside = [493, 502, 12, 2.5], night = [480, 510, 23, 2.0], night_inside = [493, 502, 23, 2.0], dock = [480, 462, 18.8, 2.0], farm = [470, 531, 12, 1.5],
		forest = [600, 460, 12, 2.0], elf = [185, 397, 12, 2.0], elf_night = [185, 397, 23, 2.0], mountain = [645, 301, 12, 1.5], frozen = [325, 122, 12, 2.0], desert = [715, 797, 12, 2.0], swamp = [240, 776, 12, 2.0], ash = [868, 558, 12, 2.0], coast = [915, 830, 12, 2.0], bridge = [655, 515, 12, 2.0]}
	for k: String in S:
		if not only.is_empty() and k not in only: continue
		var v: Array = S[k]; m.settings.zoom = v[3]; m.clock.minutes = v[2] * 60.0; m.player.position = World.centre(Vector2i(v[0], v[1])); m.cam.position = m.player.position
		await wait(25); m.cam.position = m.player.position + Vector2(0, -12); await snap(out, k)
	if only.is_empty() or "map" in only: m.hud.show_map(); await snap(out, "map"); m.hud.close()
	if only.is_empty() or "pause" in only: m.hud.show_pause(); await snap(out, "pause"); m.hud.close()
	quit()
func wait(n: int) -> void:
	for i in n: await process_frame
func snap(out: String, n: String) -> void: await wait(3); root.get_texture().get_image().save_png(out + "/" + n + ".png")
