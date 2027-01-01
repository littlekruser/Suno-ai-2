class_name Hud
extends CanvasLayer
## Everything drawn on top of the world: clock, minimap, full map, menus, joystick, messages.

signal new_game
signal continue_game
signal save_now
signal resume
signal to_title
signal interact
signal setting_changed(key: String)

const MAP := preload("res://data/map.png")
const INK := Color("f3ead6")
const GOLD := Color("e3bd6a")
var world: World
var settings: Dictionary
var root := Control.new()
var theme := Theme.new()
var play := Control.new()            # shown only while playing
var mini := Control.new()
var _place := Label.new()
var _clock := Label.new()
var prompt := Button.new()
var _banner := Label.new()
var _toast := Label.new()
var stick := Control.new()
var stick_on := false
var stick_from := Vector2.ZERO
var stick_to := Vector2.ZERO
var _cover: Control                   # the open menu / map / message, if any
var open_name := ""
var player_pos := Vector2.ZERO
var player_facing := 0
var _banner_tween: Tween
var _toast_tween: Tween

func setup(w: World, s: Dictionary) -> void:
	world = w; settings = s; layer = 10
	theme.default_font = preload("res://fonts/body.ttf")
	for st: Array in [["normal", "2c3442", "6d5a36"], ["hover", "3b4659", "e3bd6a"], ["pressed", "1e2530", "e3bd6a"], ["focus", "00000000", "e3bd6a"]]:
		var b := _box(Color(st[1]), Color(st[2])); b.set_content_margin_all(10); b.content_margin_left = 22; b.content_margin_right = 22; theme.set_stylebox(st[0], "Button", b)
	for k: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]: theme.set_color(k, "Button", INK)
	theme.set_color("font_color", "Label", INK)
	root.theme = theme; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	play.set_anchors_preset(Control.PRESET_FULL_RECT); play.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(play)
	stick.set_anchors_preset(Control.PRESET_FULL_RECT); stick.mouse_filter = Control.MOUSE_FILTER_IGNORE; stick.draw.connect(_draw_stick); play.add_child(stick)
	var info := PanelContainer.new(); info.add_theme_stylebox_override("panel", _box(Color(0.09, 0.11, 0.15, 0.82), Color("6d5a36"))); info.position = Vector2(16, 16); info.mouse_filter = Control.MOUSE_FILTER_IGNORE; play.add_child(info)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 0); info.add_child(col); col.add_child(_place); col.add_child(_clock); _place.add_theme_color_override("font_color", GOLD)
	mini.draw.connect(func() -> void: _draw_map(mini, Rect2(Vector2(4, 4), mini.size - Vector2(8, 8)), false))
	mini.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: show_map())
	mini.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; play.add_child(mini)
	var row := HBoxContainer.new(); row.name = "Row"; play.add_child(row)
	for b: Array in [["Map", show_map], ["Menu", show_pause]]:
		var x := Button.new(); x.text = b[0]; x.focus_mode = Control.FOCUS_NONE; x.pressed.connect(b[1]); x.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(x)
	prompt.focus_mode = Control.FOCUS_NONE; prompt.pressed.connect(func() -> void: interact.emit()); prompt.visible = false; play.add_child(prompt)
	_banner.add_theme_font_override("font", preload("res://fonts/title.ttf")); _banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l: Label in [_banner, _toast]:
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.06, 0.9)); l.add_theme_constant_override("outline_size", 10); l.modulate.a = 0; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(l)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	restyle(); get_viewport().size_changed.connect(layout)

func _box(bg: Color, edge: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new(); b.bg_color = bg; b.border_color = edge; b.set_border_width_all(2); b.set_corner_radius_all(6); b.set_content_margin_all(12); return b
func fs(k: float) -> int: return int(round(24.0 * k * float(settings.text_size)))
func restyle() -> void:
	theme.default_font_size = fs(1); _banner.add_theme_font_size_override("font_size", fs(1.9)); _clock.add_theme_font_size_override("font_size", fs(0.9)); layout()
func layout() -> void:
	var v := root.get_viewport_rect().size; var m := clampf(minf(v.x, v.y) * 0.29, 170, 260)
	mini.size = Vector2(m, m); mini.position = Vector2(v.x - m - 16, 16)
	var row := play.get_node("Row") as Control; row.custom_minimum_size.x = m; row.set_anchors_preset(Control.PRESET_TOP_RIGHT); row.grow_horizontal = Control.GROW_DIRECTION_BEGIN; row.offset_left = -16; row.offset_right = -16; row.offset_top = m + 26; row.offset_bottom = m + 26
	_banner.size = Vector2(v.x, 0); _banner.position = Vector2(0, v.y * (0.2 if v.x > v.y else 0.34)); _toast.size = Vector2(v.x, 0); _toast.position = Vector2(0, v.y * 0.72)
	_place_prompt()
	var again := open_name                                     # rebuild an open screen so it fits the new shape
	if again != "" and _reopen.has(again): (_reopen[again] as Callable).call()
func _place_prompt() -> void:
	var v := root.get_viewport_rect().size; prompt.reset_size(); prompt.position = Vector2((v.x - prompt.size.x) / 2.0, v.y - prompt.size.y - 40)
var _reopen := {}

func tick(pos: Vector2, facing: int, clock: DayClock, hint: String) -> void:
	player_pos = pos; player_facing = facing; _place.text = world.region_name(World.tile_of(pos)); _clock.text = clock.text(); mini.queue_redraw(); stick.queue_redraw()
	if hint != prompt.text or prompt.visible != (hint != ""): prompt.text = hint; prompt.visible = hint != ""; _place_prompt()

func banner(t: String) -> void:
	_banner.text = t
	if _banner_tween: _banner_tween.kill()
	_banner_tween = create_tween(); _banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.5); _banner_tween.tween_interval(1.8); _banner_tween.tween_property(_banner, "modulate:a", 0.0, 1.0)
func toast(t: String) -> void:
	_toast.text = t
	if _toast_tween: _toast_tween.kill()
	_toast.modulate.a = 1.0; _toast_tween = create_tween(); _toast_tween.tween_interval(1.5); _toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.7)

## World position -> the matching point on a map drawn in `r`. The dot always mirrors exactly where you stand.
static func map_point(p: Vector2, r: Rect2) -> Vector2: return r.position + p / float(Defs.SIZE * Defs.TILE) * r.size
func _draw_map(c: Control, r: Rect2, full: bool) -> void:
	c.draw_rect(r.grow(4), Color("6d5a36")); c.draw_rect(r.grow(2), Color("1a1612")); c.draw_texture_rect(MAP, r, false)
	if full:
		var f := preload("res://fonts/body.ttf"); var s := clampi(int(r.size.x / 36.0 * float(settings.text_size)), 15, 30)
		for p: Dictionary in world.info.places:
			var q := map_point(World.centre(Vector2i(p.x, p.y)), r); var sz: int = s + 4 if p.has("town") else s; var w := f.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			if not p.has("water"): c.draw_circle(q, 4.0, Color.BLACK); c.draw_circle(q, 2.8, GOLD)
			var at := Vector2(clampf(q.x - w / 2.0, r.position.x + 4, r.end.x - w - 4), q.y - 8 if not p.has("town") else q.y + sz + 8)
			c.draw_string_outline(f, at, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0.08, 0.06, 0.05, 0.9)); c.draw_string(f, at, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color("bfe3ef") if p.has("water") else INK)
	var m := map_point(player_pos, r); var k := 1.5 if full else 1.0; var a: float = [PI / 2, PI, 0.0, -PI / 2][player_facing]; var tri := PackedVector2Array()
	for o: Vector2 in [Vector2(8, 0), Vector2(-5, 5.5), Vector2(-5, -5.5)]: tri.append(m + o.rotated(a) * k)
	c.draw_circle(m, 8.5 * k, Color(0, 0, 0, 0.45)); c.draw_colored_polygon(tri, Color("ff4b3a")); tri.append(tri[0]); c.draw_polyline(tri, Color.WHITE, 1.5)

func _draw_stick() -> void:
	if not stick_on: return
	stick.draw_circle(stick_from, 74, Color(0, 0, 0, 0.25)); stick.draw_arc(stick_from, 74, 0, TAU, 48, Color(1, 1, 1, 0.45), 3.0, true); stick.draw_circle(stick_from + (stick_to - stick_from).limit_length(74), 32, Color(1, 1, 1, 0.55))

# ---- screens -------------------------------------------------------------
func close() -> void:
	if _cover: _cover.queue_free(); _cover = null
	open_name = ""
func _screen(name: String, again: Callable, dim: float) -> Control:
	close(); open_name = name; _reopen[name] = again
	_cover = ColorRect.new(); _cover.color = Color(0.04, 0.05, 0.08, dim); _cover.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(_cover); root.move_child(_banner, -1); root.move_child(_toast, -1); return _cover
func _panel(name: String, again: Callable, title: String, body: String, buttons: Array, dim := 0.55, big := false) -> void:
	var c := _screen(name, again, dim); var mid := CenterContainer.new(); mid.set_anchors_preset(Control.PRESET_FULL_RECT); c.add_child(mid)
	var p := PanelContainer.new(); var st := _box(Color(0.1, 0.12, 0.17, 0.95), Color("8a7144")); st.set_content_margin_all(28); p.add_theme_stylebox_override("panel", st); mid.add_child(p)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); v.custom_minimum_size.x = minf(440 * float(settings.text_size), root.get_viewport_rect().size.x - 100)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; p.add_child(sc); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(v)
	var fit := func() -> void: sc.custom_minimum_size = Vector2(v.custom_minimum_size.x + 10, minf(v.get_combined_minimum_size().y, root.get_viewport_rect().size.y - 90))   # scrolls only if too tall
	v.minimum_size_changed.connect(fit); fit.call_deferred()
	var h := Label.new(); h.text = title; h.add_theme_font_override("font", preload("res://fonts/title.ttf")); h.add_theme_font_size_override("font_size", fs(2.4 if big else 1.4)); h.add_theme_color_override("font_color", GOLD); h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(h)
	if body != "":
		var l := Label.new(); l.text = body; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var first := true
	for b: Array in buttons:
		var x := Button.new(); x.text = b[0]; x.pressed.connect(b[1]); x.mouse_filter = Control.MOUSE_FILTER_PASS; v.add_child(x)
		if first: x.grab_focus.call_deferred(); first = false

func show_title() -> void:
	play.visible = false; var b := []
	if SaveGame.exists(): b.append(["Continue", func() -> void: continue_game.emit()])
	b.append(["New Game", _ask_new_game])
	b.append(["Settings", show_settings.bind(show_title)])
	if not OS.has_feature("web"): b.append(["Quit", func() -> void: get_tree().quit()])
	_panel("title", show_title, "Avelmere", "An open world by the lake", b, 0.25, true)
func _ask_new_game() -> void:
	if SaveGame.exists(): show_confirm()
	else: new_game.emit()
func show_confirm() -> void:
	_panel("confirm", show_confirm, "Start over?", "You already have a saved journey. Starting a new game replaces it.", [["Keep my journey", show_title], ["Yes, start a new game", func() -> void: new_game.emit()]])
func show_pause() -> void:
	_panel("pause", show_pause, "Paused", "", [["Resume", func() -> void: resume.emit()], ["Save Game", func() -> void: save_now.emit()], ["World Map", show_map], ["Settings", show_settings.bind(show_pause)], ["How to Play", show_help], ["Save and Exit to Title", func() -> void: to_title.emit()]])
func show_settings(back: Callable) -> void:
	var names := {1.0: "Normal", 1.25: "Large", 1.5: "Extra Large"}; var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	_panel("settings", show_settings.bind(back), "Settings", "", [["Text Size: " + names.get(float(settings.text_size), "Normal"), func() -> void: setting_changed.emit("text_size")],
		["Fullscreen: " + ("On" if full else "Off"), func() -> void: setting_changed.emit("fullscreen")], ["Back", back]])
func show_help() -> void:
	_panel("help", show_help, "How to Play", "Keyboard: WASD or arrows to walk, E to use, M for map, mouse wheel to zoom, Esc for menu, F5 to save, F11 for fullscreen.\n\nTouch: drag on the left side to walk, tap anywhere to walk there, pinch to zoom.\n\nWalk through any open door to go inside. The game saves itself every minute.", [["Back", show_pause]])
func show_message(title: String, text: String) -> void:
	_panel("message", show_message.bind(title, text), title, text, [["Close", func() -> void: resume.emit()]], 0.3)
func show_map() -> void:
	var c := _screen("map", show_map, 0.8); var v := root.get_viewport_rect().size; var x := Button.new(); x.text = "Close Map"; c.add_child(x); x.pressed.connect(func() -> void: resume.emit()); x.grab_focus.call_deferred()
	var bs := x.get_combined_minimum_size(); var wide := v.x > v.y; var s := minf(v.y - 40, v.x - bs.x - 60) if wide else minf(v.x - 32, v.y - bs.y - 80)
	var r := Rect2(((v - Vector2(s, s)) / 2.0).round(), Vector2(s, s)); var d := Control.new(); d.set_anchors_preset(Control.PRESET_FULL_RECT); d.mouse_filter = Control.MOUSE_FILTER_IGNORE; d.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; c.add_child(d); d.draw.connect(func() -> void: _draw_map(d, r, true))
	if wide: r.position.x = minf(r.position.x, v.x - bs.x - s - 32); x.position = Vector2(v.x - bs.x - 16, 16)
	else: x.position = Vector2((v.x - bs.x) / 2.0, r.end.y + 20)
