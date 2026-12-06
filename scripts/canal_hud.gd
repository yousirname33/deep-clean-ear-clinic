class_name CanalHud
extends CanvasLayer
## On-screen controls and readouts for the otoscope view.

var game: CanalGame
var root: Control
var time_lbl: Label
var score_lbl: Label
var combo_lbl: Label
var name_lbl: Label
var comfort: ComfortMeter
var depth_bar: DepthBar
var hint_panel: PanelContainer
var hint_lbl: Label
var hint_time := 0.0
var tool_btns: Array[Button] = []
var popups: Array = []
var pause_btn: Button
var paused_panel: Control
var left_box: HFlowContainer
var left_t := 0.0
var left_sig := ""

func _ready() -> void:
	layer = 2
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := Panel.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, 230)
	top.add_theme_stylebox_override("panel", UiKit.flat(Color(0, 0, 0, 0.0)))
	root.add_child(top)

	pause_btn = UiKit.button("II", 44)
	pause_btn.position = Vector2(30, 60)
	pause_btn.size = Vector2(110, 110)
	pause_btn.pressed.connect(_on_pause)
	root.add_child(pause_btn)

	time_lbl = UiKit.label("1:30", 64, Color.WHITE)
	time_lbl.position = Vector2(160, 70)
	root.add_child(time_lbl)
	score_lbl = UiKit.label("0", 64, Color(1, 0.88, 0.45))
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	score_lbl.position = Vector2(-460, 70)
	score_lbl.size = Vector2(420, 80)
	root.add_child(score_lbl)
	name_lbl = UiKit.label(String(game.patient.get("name", "")), 34, Color(1, 1, 1, 0.6))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	name_lbl.position = Vector2(0, 20)
	root.add_child(name_lbl)

	comfort = ComfortMeter.new()
	comfort.game = game
	comfort.position = Vector2(40, 190)
	comfort.size = Vector2(640, 70)
	root.add_child(comfort)

	combo_lbl = UiKit.label("", 54, Color(1, 0.6, 0.24))
	combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	combo_lbl.position = Vector2(0, 290)
	root.add_child(combo_lbl)

	depth_bar = DepthBar.new()
	depth_bar.game = game
	depth_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	depth_bar.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	depth_bar.offset_left = -170
	depth_bar.offset_right = -20
	depth_bar.offset_top = 420
	depth_bar.offset_bottom = -420
	root.add_child(depth_bar)

	# what is still in the ear, as chips under the scope
	var lp := VBoxContainer.new()
	lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lp.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lp.offset_left = 40
	lp.offset_right = -200
	lp.offset_top = 1600
	lp.offset_bottom = 1900
	lp.add_theme_constant_override("separation", 10)
	root.add_child(lp)
	lp.add_child(UiKit.label("STILL IN THE EAR", 28, Color(1, 1, 1, 0.45)))
	left_box = HFlowContainer.new()
	left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_box.add_theme_constant_override("h_separation", 12)
	left_box.add_theme_constant_override("v_separation", 12)
	lp.add_child(left_box)

	hint_panel = PanelContainer.new()
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", UiKit.flat(Color(0.06, 0.06, 0.08, 0.82), 24, Color(1, 0.7, 0.28, 0.6)))
	hint_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint_panel.position = Vector2(-460, 360)
	hint_panel.custom_minimum_size = Vector2(920, 0)
	hint_lbl = UiKit.label("", 38, Color.WHITE)
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.custom_minimum_size = Vector2(880, 0)
	hint_panel.add_child(hint_lbl)
	hint_panel.visible = false
	root.add_child(hint_panel)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -260
	bar.offset_bottom = -40
	bar.offset_left = 20
	bar.offset_right = -20
	bar.add_theme_constant_override("separation", 16)
	root.add_child(bar)
	for i in 4:
		var b := ToolButton.new()
		b.tool_id = i
		b.label = CanalGame.TOOL_NAMES[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 28)
		b.pressed.connect(func(): game.set_tool(i))
		bar.add_child(b)
		tool_btns.append(b)
	refresh_tools()

func refresh_tools() -> void:
	for b in tool_btns:
		b.selected = b.tool_id == game.tool
		b.queue_redraw()

func hint(text: String, secs: float) -> void:
	hint_lbl.text = text
	hint_time = secs
	hint_panel.visible = text != ""
	hint_panel.reset_size()

func popup(text: String, col: Color) -> void:
	var l := UiKit.label(text, 60, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 14)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	var vs := root.get_viewport_rect().size
	l.size = Vector2(vs.x, 90)
	l.position = Vector2(0, vs.y * 0.42 - popups.size() * 70)
	root.add_child(l)
	popups.append([l, 1.3])

func combo(text: String) -> void:
	combo_lbl.text = text
	combo_lbl.scale = Vector2(1.3, 1.3)

func update_hud() -> void:
	var dt := get_process_delta_time()
	var sec := int(ceil(game.time_left))
	time_lbl.text = "%d:%02d" % [sec / 60, sec % 60]
	time_lbl.modulate = Color(1, 0.3, 0.3) if game.time_left < 10.0 and int(game.t_elapsed * 4) % 2 == 0 else Color.WHITE
	score_lbl.text = str(game.score)
	if game.mult <= 1.0:
		combo_lbl.text = ""
	combo_lbl.scale = combo_lbl.scale.lerp(Vector2.ONE, minf(1.0, dt * 8.0))
	comfort.queue_redraw()
	depth_bar.queue_redraw()
	left_t -= dt
	if left_t <= 0.0:
		left_t = 0.25
		_refresh_left()
	if hint_time > 0.0:
		hint_time -= dt
		if hint_time <= 0.0:
			hint_panel.visible = false
	for i in range(popups.size() - 1, -1, -1):
		var p = popups[i]
		p[1] -= dt
		p[0].position.y -= dt * 90.0
		p[0].modulate.a = clampf(p[1] * 2.0, 0.0, 1.0)
		if p[1] <= 0.0:
			p[0].queue_free()
			popups.remove_at(i)

func _process(_dt: float) -> void:
	if game.result != CanalGame.RES_NONE:
		update_hud()

func _on_pause() -> void:
	if paused_panel:
		return
	get_tree().paused = true
	Sfx.stop_loops()
	paused_panel = UiKit.menu_panel("PAUSED", [
		["RESUME", func(): _resume()],
		["QUIT TO LOBBY", func(): _quit()],
	])
	paused_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	root.add_child(paused_panel)

func _resume() -> void:
	get_tree().paused = false
	paused_panel.queue_free()
	paused_panel = null

func _quit() -> void:
	_resume()
	game.result = CanalGame.RES_WALKOUT
	game.flinches = 3
	game.end_timer = 99.0


class ComfortMeter extends Control:
	var game: CanalGame
	func _draw() -> void:
		var pf := clampf(game.pain / 100.0, 0.0, 1.0)
		var r := 30.0
		var c := Vector2(r, size.y * 0.5)
		draw_circle(c, r, Color(1, 0.83, 0.42).lerp(Color(1, 0.35, 0.29), pf))
		var eye := r * (0.08 if pf > 0.7 else 0.13)
		draw_circle(c + Vector2(-r * 0.35, -r * 0.2), eye, Color(0.16, 0.1, 0.06))
		draw_circle(c + Vector2(r * 0.35, -r * 0.2), eye, Color(0.16, 0.1, 0.06))
		var pts := PackedVector2Array()
		var curve := (0.35 - pf) * r * 0.9
		for i in 9:
			var t := i / 8.0
			pts.append(c + Vector2(lerpf(-r * 0.4, r * 0.4, t), r * 0.35 + curve * sin(t * PI)))
		draw_polyline(pts, Color(0.16, 0.1, 0.06), 4.0, true)
		var x0 := r * 2.0 + 20.0
		var w := size.x - x0 - 120.0
		draw_rect(Rect2(x0, c.y - 11, w, 22), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(x0, c.y - 11, w * pf, 22), Color(0.36, 0.84, 0.48).lerp(Color(1, 0.23, 0.23), pf))
		for i in 3:
			draw_circle(Vector2(x0 + w + 30 + i * 32, c.y), 11, Color(1, 0.23, 0.23) if i < game.flinches else Color(1, 1, 1, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(x0, c.y - 20), "PATIENT COMFORT", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, 0.55))


class DepthBar extends Control:
	var game: CanalGame
	func _draw() -> void:
		var x := size.x * 0.5
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.18), 18.0, true)
		var f := clampf((game.s_tip + 0.3) / (game.canal.length + 0.3), 0.0, 1.0)
		var y := size.y * (1.0 - f)
		draw_circle(Vector2(x, y), 34.0, Color(0.56, 0.78, 1.0, 0.85))
		draw_circle(Vector2(x, 0), 20.0, Color(0.85, 0.82, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(0, -36), "DEEPER", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color(1, 1, 1, 0.6))
		draw_string(ThemeDB.fallback_font, Vector2(0, size.y + 50), "OUT", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color(1, 1, 1, 0.6))
		for i in 3:
			var yy := y + (i - 1) * 16.0
			draw_line(Vector2(x - 12, yy), Vector2(x + 12, yy), Color(0, 0, 0, 0.4), 3.0)


class ToolButton extends Button:
	var tool_id := 0
	var selected := false
	var label := ""
	func _ready() -> void:
		custom_minimum_size = Vector2(0, 220)
		add_theme_stylebox_override("normal", UiKit.flat(Color(0.14, 0.14, 0.17, 0.92), 26))
		add_theme_stylebox_override("hover", UiKit.flat(Color(0.18, 0.18, 0.22, 0.92), 26))
		add_theme_stylebox_override("pressed", UiKit.flat(Color(0.22, 0.2, 0.16, 0.95), 26))
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		alignment = HORIZONTAL_ALIGNMENT_CENTER
		vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	func _draw() -> void:
		if selected:
			draw_style_box(UiKit.flat(Color(0.25, 0.2, 0.12, 0.95), 26, Color(1, 0.7, 0.28), 5), Rect2(Vector2.ZERO, size))
		draw_string(ThemeDB.fallback_font, Vector2(0, size.y * 0.82), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Color(1, 0.82, 0.55) if selected else Color(1, 1, 1, 0.7))
		var c := Vector2(size.x * 0.5, size.y * 0.4)
		var a := size.y * 0.2
		var steel := Color(0.8, 0.83, 0.86)
		match tool_id:
			CanalGame.CURETTE:
				draw_line(c + Vector2(a, a), c - Vector2(a * 0.5, a * 0.5), steel, 6.0, true)
				draw_arc(c - Vector2(a * 0.68, a * 0.68), a * 0.22, 0, TAU, 24, steel, 5.0, true)
			CanalGame.TWEEZERS:
				draw_line(c + Vector2(a * 0.9, a * 0.6), c - Vector2(a * 0.8, a * 0.7), steel, 6.0, true)
				draw_line(c + Vector2(a * 0.6, a * 0.9), c - Vector2(a * 0.7, a * 0.8), steel, 6.0, true)
			CanalGame.SUCTION:
				draw_line(c + Vector2(a * 0.9, a * 0.9), c - Vector2(a * 0.6, a * 0.6), steel, 16.0, true)
				draw_circle(c - Vector2(a * 0.6, a * 0.6), 6.0, Color(0.05, 0.05, 0.05))
			_:
				draw_line(c + Vector2(a * 0.9, a * 0.9), c - Vector2(a * 0.5, a * 0.5), Color(0.85, 0.93, 1.0), 14.0, true)
				for i in 3:
					draw_circle(c - Vector2(a * 0.85, a * 0.85) + Vector2(i * 9 - 9, -i * 9 + 9), 5.0, Color(0.35, 0.72, 0.94))

const CHIP_COLORS := [Color(0.95, 0.66, 0.16), Color(0.93, 0.88, 0.72), Color(0.55, 0.32, 0.12), Color(0.45, 0.25, 0.1), Color(0.3, 0.25, 0.2), Color(0.95, 0.3, 0.55), Color(0.35, 0.6, 0.3), Color(0.85, 0.85, 0.35)]

func _refresh_left() -> void:
	var counts := {}
	for it in game.items:
		if it.state == EarItem.ATTACHED or it.state == EarItem.PULLING:
			counts[it.type] = int(counts.get(it.type, 0)) + 1
	var sig := str(counts)
	if sig == left_sig:
		return
	left_sig = sig
	for c in left_box.get_children():
		c.queue_free()
	if counts.is_empty():
		left_box.add_child(UiKit.label("Nothing! Back out to finish.", 34, Color(0.55, 1, 0.7)))
		return
	for t in counts:
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", UiKit.flat(Color(1, 1, 1, 0.07), 26, CHIP_COLORS[t] * Color(1, 1, 1, 0.7)))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		chip.add_child(h)
		var dot := ColorRect.new()
		dot.color = CHIP_COLORS[t]
		dot.custom_minimum_size = Vector2(22, 22)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		h.add_child(UiKit.label("%s  x%d" % [EarItem.NAMES[t].capitalize(), counts[t]], 32, Color(1, 1, 1, 0.9)))
		left_box.add_child(chip)
